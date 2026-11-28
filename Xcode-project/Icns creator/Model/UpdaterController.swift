//
//  UpdaterController.swift
//  Icns creator
//
//  Sparkle updater wrapper used by the "Check for Updates..." menu item
//

import Combine
import Sparkle

/// View model that owns the Sparkle updater and publishes
/// whether the user can currently trigger an update check
final class UpdaterController: ObservableObject {
    private let updaterController: SPUStandardUpdaterController

    @Published var canCheckForUpdates = false

    init() {
        updaterController = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
        updaterController.updater.publisher(for: \.canCheckForUpdates)
            .assign(to: &$canCheckForUpdates)
    }

    func checkForUpdates() {
        updaterController.updater.checkForUpdates()
    }
}
