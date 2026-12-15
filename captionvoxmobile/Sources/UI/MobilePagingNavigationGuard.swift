import SwiftUI
import UIKit

/// Keeps the navigation controller's full-content back gesture from competing
/// with a visible pager. The separate system edge-back gesture stays untouched.
struct MobilePagingNavigationGuard: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.refreshReservation()
    }

    static func dismantleUIViewController(_ controller: Controller, coordinator: ()) {
        controller.stopReservation()
    }

    final class Controller: UIViewController {
        private let owner = UUID()
        private var isVisible = false
        private var leaseKey: ObjectIdentifier?
        private weak var leasedRecognizer: UIGestureRecognizer?

        override func loadView() {
            let background = UIView(frame: .zero)
            background.backgroundColor = .clear
            background.isUserInteractionEnabled = false
            background.accessibilityElementsHidden = true
            view = background
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            isVisible = true
            refreshReservation()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            isVisible = true
            refreshReservation()
        }

        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            stopReservation()
        }

        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            if parent == nil { stopReservation() }
            else { refreshReservation() }
        }

        func refreshReservation() {
            guard isVisible else { return }
            guard let recognizer = nearestNavigationController()?.interactiveContentPopGestureRecognizer else {
                releaseReservation()
                return
            }
            if leasedRecognizer !== recognizer {
                releaseReservation()
                leasedRecognizer = recognizer
                leaseKey = ObjectIdentifier(recognizer)
            }
            MobileContentPopReservations.acquire(recognizer, owner: owner)
        }

        func stopReservation() {
            isVisible = false
            releaseReservation()
        }

        private func releaseReservation() {
            if let leaseKey { MobileContentPopReservations.release(leaseKey, owner: owner) }
            leaseKey = nil
            leasedRecognizer = nil
        }

        private func nearestNavigationController() -> UINavigationController? {
            var current: UIViewController? = self
            while let controller = current {
                if let navigation = controller as? UINavigationController { return navigation }
                if let navigation = controller.navigationController { return navigation }
                current = controller.parent
            }
            return nil
        }
    }
}

/// Appearing and disappearing pagers can overlap during navigation. The final
/// owner restores the original setting, including an originally disabled one.
@MainActor
private enum MobileContentPopReservations {
    @MainActor private final class Reservation {
        weak var recognizer: UIGestureRecognizer?
        let originalEnabled: Bool
        var owners: Set<UUID> = []

        init(_ recognizer: UIGestureRecognizer) {
            self.recognizer = recognizer
            originalEnabled = recognizer.isEnabled
        }
    }

    private static var reservations: [ObjectIdentifier: Reservation] = [:]

    static func acquire(_ recognizer: UIGestureRecognizer, owner: UUID) {
        let key = ObjectIdentifier(recognizer)
        let reservation: Reservation
        if let existing = reservations[key], existing.recognizer === recognizer {
            reservation = existing
        } else {
            reservation = Reservation(recognizer)
            reservations[key] = reservation
        }
        reservation.owners.insert(owner)
        recognizer.isEnabled = false
    }

    static func release(_ key: ObjectIdentifier, owner: UUID) {
        guard let reservation = reservations[key], reservation.owners.remove(owner) != nil else { return }
        if reservation.owners.isEmpty {
            reservation.recognizer?.isEnabled = reservation.originalEnabled
            reservations.removeValue(forKey: key)
        } else {
            reservation.recognizer?.isEnabled = false
        }
    }
}
