import CoreLocation
import Foundation

enum LocationServiceError: LocalizedError {
    case servicesDisabled
    case permissionDenied
    case unavailable
    case timedOut

    var errorDescription: String? {
        switch self {
        case .servicesDisabled:
            return "macOS Location Services are turned off. Enable them in System Settings → Privacy & Security → Location Services, or use Manual City search."
        case .permissionDenied:
            return "Device location was denied. Enable Location Services for CirroPane in System Settings → Privacy & Security → Location Services, or use Manual City search."
        case .unavailable:
            return "Device location is currently unavailable. Try again or use Manual City search."
        case .timedOut:
            return "Device location request timed out. Try again or use Manual City search."
        }
    }
}

@MainActor
final class LocationService: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var pendingContinuation: CheckedContinuation<(latitude: Double, longitude: Double), Error>?
    private var timeoutTask: Task<Void, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func requestCoarseCoordinates() async throws -> (latitude: Double, longitude: Double) {
        if !CLLocationManager.locationServicesEnabled() {
            throw LocationServiceError.servicesDisabled
        }

        let status = manager.authorizationStatus
        if status == .denied || status == .restricted {
            throw LocationServiceError.permissionDenied
        }

        cancelPending(with: LocationServiceError.unavailable)

        return try await withCheckedThrowingContinuation { continuation in
            self.pendingContinuation = continuation
            self.timeoutTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(12))
                self?.cancelPending(with: LocationServiceError.timedOut)
            }

            if status == .notDetermined {
                manager.requestWhenInUseAuthorization()
            } else {
                manager.requestLocation()
            }
        }
    }

    private func finish(with result: Result<(latitude: Double, longitude: Double), Error>) {
        timeoutTask?.cancel()
        timeoutTask = nil
        guard let continuation = pendingContinuation else { return }
        pendingContinuation = nil
        continuation.resume(with: result)
    }

    private func cancelPending(with error: Error) {
        finish(with: .failure(error))
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            guard let self, self.pendingContinuation != nil else { return }
            switch status {
            case .authorized, .authorizedAlways, .authorizedWhenInUse:
                self.manager.requestLocation()
            case .denied, .restricted:
                self.finish(with: .failure(LocationServiceError.permissionDenied))
            case .notDetermined:
                break
            @unknown default:
                self.finish(with: .failure(LocationServiceError.unavailable))
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        let rawLat = loc.coordinate.latitude
        let rawLon = loc.coordinate.longitude
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let lat = try OpenMeteoClient.roundCoordinate(rawLat)
                let lon = try OpenMeteoClient.roundCoordinate(rawLon)
                try OpenMeteoClient.validateLatLon(lat, lon)
                self.finish(with: .success((lat, lon)))
            } catch {
                self.finish(with: .failure(error))
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let clError = error as? CLError
        Task { @MainActor [weak self] in
            guard let self else { return }
            if clError?.code == .denied {
                self.finish(with: .failure(LocationServiceError.permissionDenied))
            } else {
                self.finish(with: .failure(LocationServiceError.unavailable))
            }
        }
    }
}
