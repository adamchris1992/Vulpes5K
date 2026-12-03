import CoreLocation
import CoreMotion
import Foundation

struct TrackedPoint: Sendable {
    let latitude: Double
    let longitude: Double
    let altitude: Double
    let timestamp: Date
    let horizontalAccuracy: Double

    var clLocation: CLLocation {
        CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude),
            altitude: altitude,
            horizontalAccuracy: horizontalAccuracy,
            verticalAccuracy: 10,
            timestamp: timestamp
        )
    }
}

private final class PedometerBox: @unchecked Sendable {
    let pedometer = CMPedometer()
}

@MainActor
@Observable
final class LocationPedometerManager: NSObject {
    var totalDistanceMeters: Double = 0
    var currentPaceSecondsPerKm: Double?
    var currentCadenceSPM: Double?
    var routePoints: [TrackedPoint] = []
    var authorizationStatus: CLAuthorizationStatus = .notDetermined

    private let locationManager = CLLocationManager()
    private let pedometerBox = PedometerBox()
    private var lastLocation: CLLocation?
    private var activeEnvironment: WorkoutEnvironment = .outdoor
    private var strideCalibrationFactor: Double = 1.0
    private var rawPedometerDistance: Double = 0
    private var isTracking = false
    private let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    override init() {
        super.init()
        guard !isRunningTests else { return }
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.activityType = .fitness
        locationManager.distanceFilter = 5
        authorizationStatus = locationManager.authorizationStatus
    }

    func requestPermissions(for environment: WorkoutEnvironment) {
        guard !isRunningTests else { return }
        if environment == .outdoor {
            if locationManager.authorizationStatus == .notDetermined {
                locationManager.requestWhenInUseAuthorization()
            }
        }
    }

    func startTracking(environment: WorkoutEnvironment, strideCalibrationFactor: Double) {
        self.activeEnvironment = environment
        self.strideCalibrationFactor = strideCalibrationFactor
        self.totalDistanceMeters = 0
        self.currentPaceSecondsPerKm = nil
        self.currentCadenceSPM = nil
        self.routePoints = []
        self.lastLocation = nil
        self.rawPedometerDistance = 0
        self.isTracking = true

        guard !isRunningTests else { return }

        switch environment {
        case .outdoor:
            let status = locationManager.authorizationStatus
            if status == .notDetermined {
                locationManager.requestWhenInUseAuthorization()
            }
            if status == .authorizedAlways || status == .authorizedWhenInUse {
                locationManager.allowsBackgroundLocationUpdates = true
                locationManager.showsBackgroundLocationIndicator = true
            }
            locationManager.pausesLocationUpdatesAutomatically = false
            locationManager.startUpdatingLocation()
        case .treadmill:
            guard CMPedometer.isStepCountingAvailable() else { return }
            beginPedometerUpdates(from: Date())
        }
    }

    nonisolated private func beginPedometerUpdates(from startDate: Date) {
        pedometerBox.pedometer.startUpdates(from: startDate) { [weak self] data, _ in
            guard let data else { return }
            let distance = data.distance?.doubleValue ?? 0
            let cadence = data.currentCadence.map { $0.doubleValue * 60.0 }
            let pace = data.currentPace.map { $0.doubleValue * 1000.0 }
            Task { @MainActor [weak self] in
                guard let self, self.isTracking, self.activeEnvironment == .treadmill else { return }
                self.rawPedometerDistance = distance
                self.totalDistanceMeters = distance * self.strideCalibrationFactor
                self.currentCadenceSPM = cadence
                if let pace, pace > 0 {
                    self.currentPaceSecondsPerKm = pace / max(0.5, self.strideCalibrationFactor)
                }
            }
        }
    }

    func stopTracking() {
        isTracking = false
        guard !isRunningTests else { return }
        locationManager.stopUpdatingLocation()
        locationManager.allowsBackgroundLocationUpdates = false
        locationManager.showsBackgroundLocationIndicator = false
        pedometerBox.pedometer.stopUpdates()
    }

    func updatedCalibrationMultiplier(consoleDistanceMeters: Double, currentFactor: Double) -> Double? {
        guard totalDistanceMeters > 50, consoleDistanceMeters > 50 else { return nil }
        let ratio = consoleDistanceMeters / totalDistanceMeters
        let newFactor = currentFactor * ratio
        return min(1.5, max(0.5, newFactor))
    }
}

extension LocationPedometerManager: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.authorizationStatus = status
            if self.isTracking,
               self.activeEnvironment == .outdoor,
               (status == .authorizedAlways || status == .authorizedWhenInUse) {
                self.locationManager.allowsBackgroundLocationUpdates = true
                self.locationManager.showsBackgroundLocationIndicator = true
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let extracted = locations.compactMap { loc -> (TrackedPoint, Double)? in
            guard loc.horizontalAccuracy >= 0 && loc.horizontalAccuracy <= 35 else { return nil }
            let point = TrackedPoint(
                latitude: loc.coordinate.latitude,
                longitude: loc.coordinate.longitude,
                altitude: loc.altitude,
                timestamp: loc.timestamp,
                horizontalAccuracy: loc.horizontalAccuracy
            )
            return (point, loc.speed)
        }
        guard !extracted.isEmpty else { return }

        Task { @MainActor [weak self] in
            guard let self, self.isTracking, self.activeEnvironment == .outdoor else { return }
            for (point, speed) in extracted {
                let loc = point.clLocation
                if let last = self.lastLocation {
                    let delta = loc.distance(from: last)
                    if delta >= 1.0 && delta < 100.0 {
                        self.totalDistanceMeters += delta
                    }
                }
                self.lastLocation = loc
                self.routePoints.append(point)
                if speed > 0.4 {
                    self.currentPaceSecondsPerKm = 1000.0 / speed
                }
            }
        }
    }
}
