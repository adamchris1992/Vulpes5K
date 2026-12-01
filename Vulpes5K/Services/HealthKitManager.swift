import CoreLocation
import Foundation
import HealthKit

@MainActor
@Observable
final class HealthKitManager {
    var isAuthorized: Bool = false

    private let healthStore = HKHealthStore()
    private let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    var isAvailable: Bool {
        !isRunningTests && HKHealthStore.isHealthDataAvailable()
    }

    func requestAuthorization() async -> Bool {
        guard isAvailable else { return false }

        var readTypes: Set<HKObjectType> = []
        if let hrType = HKObjectType.quantityType(forIdentifier: .heartRate) {
            readTypes.insert(hrType)
        }
        if let dobType = HKObjectType.characteristicType(forIdentifier: .dateOfBirth) {
            readTypes.insert(dobType)
        }

        var shareTypes: Set<HKSampleType> = [HKObjectType.workoutType(), HKSeriesType.workoutRoute()]
        if let distanceType = HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning) {
            shareTypes.insert(distanceType)
        }

        do {
            try await healthStore.requestAuthorization(toShare: shareTypes, read: readTypes)
            isAuthorized = true
            return true
        } catch {
            isAuthorized = false
            return false
        }
    }

    func fetchUserAge() -> Int? {
        guard isAvailable else { return nil }
        do {
            let components = try healthStore.dateOfBirthComponents()
            guard let birthDate = Calendar.current.date(from: components) else { return nil }
            let ageComponents = Calendar.current.dateComponents([.year], from: birthDate, to: Date())
            return ageComponents.year
        } catch {
            return nil
        }
    }

    func saveWorkout(
        startDate: Date,
        endDate: Date,
        distanceMeters: Double,
        environment: WorkoutEnvironment,
        routePoints: [TrackedPoint]
    ) async {
        guard isAvailable else { return }

        let config = HKWorkoutConfiguration()
        config.activityType = .running
        config.locationType = environment == .outdoor ? .outdoor : .indoor

        let builder = HKWorkoutBuilder(healthStore: healthStore, configuration: config, device: .local())
        do {
            try await builder.beginCollection(at: startDate)
            if distanceMeters > 0,
               let distanceType = HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning) {
                let quantity = HKQuantity(unit: .meter(), doubleValue: distanceMeters)
                let sample = HKCumulativeQuantitySample(
                    type: distanceType,
                    quantity: quantity,
                    start: startDate,
                    end: endDate
                )
                try await builder.addSamples([sample])
            }
            try await builder.endCollection(at: endDate)
            guard let workout = try await builder.finishWorkout() else { return }

            if environment == .outdoor, !routePoints.isEmpty {
                let routeBuilder = HKWorkoutRouteBuilder(healthStore: healthStore, device: .local())
                let locations = routePoints.map(\.clLocation)
                try await routeBuilder.insertRouteData(locations)
                try await routeBuilder.finishRoute(with: workout, metadata: nil)
            }
        } catch {
            // HealthKit save failed gracefully
        }
    }
}
