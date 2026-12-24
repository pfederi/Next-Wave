import SwiftUI
import UserNotifications
import BackgroundTasks

class BackgroundTaskManager {
    static let shared = BackgroundTaskManager()
    
    func registerBackgroundTasks() {
        // Register midnight task
        BGTaskScheduler.shared.register(forTaskWithIdentifier: "com.nextwave.midnight", using: nil) { task in
            if let task = task as? BGProcessingTask {
                self.handleMidnightTask(task)
            }
        }
        
        // Register evening widget refresh task
        BGTaskScheduler.shared.register(forTaskWithIdentifier: "com.nextwave.widget-refresh", using: nil) { task in
            if let task = task as? BGProcessingTask {
                self.handleWidgetRefreshTask(task)
            }
        }

        // Register badge-check task (notify when new badges are earned)
        BGTaskScheduler.shared.register(forTaskWithIdentifier: "com.nextwave.badge-check", using: nil) { task in
            if let task = task as? BGProcessingTask {
                self.handleBadgeCheckTask(task)
            }
        }

        scheduleMidnightTask()
        scheduleWidgetRefreshTask()
        scheduleBadgeCheckTask()
    }

    func scheduleBadgeCheckTask() {
        let request = BGProcessingTaskRequest(identifier: "com.nextwave.badge-check")
        request.earliestBeginDate = Date(timeIntervalSinceNow: 30 * 60) // ~30 min
        request.requiresNetworkConnectivity = true
        request.requiresExternalPower = false
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            print("📱 Could not schedule badge-check task: \(error)")
        }
    }

    private func handleBadgeCheckTask(_ task: BGProcessingTask) {
        task.expirationHandler = {
            task.setTaskCompleted(success: false)
        }
        // Reschedule the next run first, then do the work.
        scheduleBadgeCheckTask()
        Task {
            await BadgeNotifier.shared.checkAndNotify()
            task.setTaskCompleted(success: true)
        }
    }
    
    private func scheduleMidnightTask() {
        let request = BGProcessingTaskRequest(identifier: "com.nextwave.midnight")
        
        let calendar = Calendar.current
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: Date()),
              let nextMidnight = calendar.date(bySettingHour: 0, minute: 0, second: 0, of: tomorrow) else {
            return
        }
        
        request.earliestBeginDate = nextMidnight
        request.requiresNetworkConnectivity = false
        request.requiresExternalPower = false
        
        do {
            try BGTaskScheduler.shared.submit(request)
            // Background task scheduled for midnight
        } catch {
            // Could not schedule background task
        }
    }
    
    private func handleMidnightTask(_ task: BGProcessingTask) {
        task.expirationHandler = {
            task.setTaskCompleted(success: false)
        }
        
        NotificationCenter.default.post(name: NSNotification.Name("MidnightUpdate"), object: nil)
        
        scheduleMidnightTask()
        
        task.setTaskCompleted(success: true)
    }
    
    private func handleWidgetRefreshTask(_ task: BGProcessingTask) {
        task.expirationHandler = {
            task.setTaskCompleted(success: false)
        }
        
        // Load fresh departure data for widgets
        Task {
            await refreshWidgetData()
            task.setTaskCompleted(success: true)
        }
        
        // Schedule next widget refresh
        scheduleWidgetRefreshTask()
    }
    
    private func scheduleWidgetRefreshTask() {
        let request = BGProcessingTaskRequest(identifier: "com.nextwave.widget-refresh")
        
        let calendar = Calendar.current
        let now = Date()
        
        // Schedule for 17:00 today, or 17:00 tomorrow if it's already past 17:00
        let hour = calendar.component(.hour, from: now)
        let targetTime: Date
        
        if hour < 17 {
            // Schedule for 17:00 today
            targetTime = calendar.date(bySettingHour: 17, minute: 0, second: 0, of: now) ?? now
        } else {
            // Schedule for 17:00 tomorrow
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
            targetTime = calendar.date(bySettingHour: 17, minute: 0, second: 0, of: tomorrow) ?? tomorrow
        }
        
        request.earliestBeginDate = targetTime
        request.requiresNetworkConnectivity = true
        request.requiresExternalPower = false
        
        do {
            try BGTaskScheduler.shared.submit(request)
            print("📱 Scheduled widget refresh task for \(targetTime)")
        } catch {
            print("📱 Could not schedule widget refresh task: \(error)")
        }
    }
    
    @MainActor
    private func refreshWidgetData() async {
        print("🔄 Background widget data refresh started")
        
        // Check if widget requested refresh
        let userDefaults = UserDefaults(suiteName: "group.com.federi.Next-Wave")
        _ = userDefaults?.bool(forKey: "widget_needs_fresh_data") ?? false
        
        // Always try to refresh widget data in background, not just when requested
        let favorites = FavoriteStationsManager.shared.favorites
        if !favorites.isEmpty {
            print("🔄 Loading fresh departure data for \(favorites.count) favorite stations")
            
            // Load fresh departure data
            await FavoriteStationsManager.shared.loadDepartureDataForWidgets()
            
            // Clear any refresh flags
            userDefaults?.set(false, forKey: "widget_needs_fresh_data")
            userDefaults?.removeObject(forKey: "widget_requested_refresh")
            
            print("🔄 Background widget data refresh completed")
        } else {
            print("🔄 No favorite stations - skipping background refresh")
        }
    }
}

@main
struct NextWaveApp: App {
    @StateObject private var appSettings: AppSettings
    @StateObject private var viewModel: ScheduleViewModel
    @StateObject private var lakeStationsViewModel = LakeStationsViewModel()
    @StateObject private var importCoordinator = GPXImportCoordinator.shared
    @State private var spotLink: SpotLink?
    @State private var spotReloadToken = 0
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var systemColorScheme
    
    init() {
        let appSettings = AppSettings()
        let viewModel = ScheduleViewModel(appSettings: appSettings)
        self._appSettings = StateObject(wrappedValue: appSettings)
        self._viewModel = StateObject(wrappedValue: viewModel)
        
        // Configure HTTP cache for better performance
        // Increase cache size to 50MB memory and 100MB disk
        // This allows iOS to cache API responses and serve them instantly
        let memoryCapacity = 50 * 1024 * 1024  // 50 MB
        let diskCapacity = 100 * 1024 * 1024   // 100 MB
        let cache = URLCache(memoryCapacity: memoryCapacity, diskCapacity: diskCapacity)
        URLCache.shared = cache
        
        // Set the delegate first so a launch-from-notification tap is handled.
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
        requestNotificationPermissions()
        let coloredAppearance = UINavigationBarAppearance()
        coloredAppearance.backgroundColor = UIColor(Color("background-color"))
        
        UINavigationBar.appearance().standardAppearance = coloredAppearance
        UINavigationBar.appearance().compactAppearance = coloredAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = coloredAppearance
        
        UITableView.appearance().backgroundColor = UIColor(Color("background-color"))
        UICollectionView.appearance().backgroundColor = UIColor(Color("background-color"))
        
        BackgroundTaskManager.shared.registerBackgroundTasks()
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(viewModel)
                .environmentObject(appSettings)
                .environmentObject(lakeStationsViewModel)
                .environmentObject(CheckinStore.shared)
                .preferredColorScheme(appSettings.theme == .system ? nil : (appSettings.isDarkMode ? .dark : .light))
                .task {
                    // Establish anonymous Supabase session for wave check-ins (best effort)
                    if appSettings.enableWaveCheckIn {
                        Task { try? await SupabaseManager.shared.ensureSession() }
                    }

                    // Preload weather data first (faster, more important for users)
                    await WeatherAPI.shared.preloadData()
                    
                    // Preload water levels from MeteoNews
                    await MeteoNewsAPI.shared.preloadData()
                    
                    // Then preload vessel data
                    await VesselAPI.shared.preloadData()
                    
                    // DON'T load widget data on app start - let background loading handle it
                    // This prevents duplicate API calls at startup
                }
                .onChange(of: scenePhase) { oldPhase, newPhase in
                    if newPhase == .active {
                        Task {
                            await MainActor.run {
                                viewModel.appWillEnterForeground()
                                lakeStationsViewModel.appWillEnterForeground()
                            }
                        }
                        // Notify about any badges earned while away.
                        if appSettings.enableWaveCheckIn {
                            Task { await BadgeNotifier.shared.checkAndNotify() }
                        }
                    } else if newPhase == .background {
                        // Load widget data when app goes to background
                        // This ensures widgets have fresh data without slowing down app start
                        Task {
                            await loadWidgetDataInBackground()
                        }
                    }
                }
                .onOpenURL { url in
                    if url.isFileURL && url.pathExtension.lowercased() == "gpx" {
                        // "Open in Next Wave" of a .gpx file.
                        let didAccess = url.startAccessingSecurityScopedResource()
                        let temp = FileManager.default.temporaryDirectory
                            .appendingPathComponent(UUID().uuidString).appendingPathExtension("gpx")
                        try? FileManager.default.copyItem(at: url, to: temp)
                        if didAccess { url.stopAccessingSecurityScopedResource() }
                        Task {
                            if lakeStationsViewModel.lakes.isEmpty { await lakeStationsViewModel.loadLakes() }
                            await importCoordinator.handleFile(temp, lakes: lakeStationsViewModel.lakes)
                        }
                    } else {
                        handleDeepLink(url)
                    }
                }
                .sheet(item: $importCoordinator.summary) { summary in
                    GPXImportSummaryView(summary: summary) { importCoordinator.summary = nil }
                }
                .sheet(item: $spotLink) { spot in
                    SpotPassingsSheet(spot: spot,
                                      lakes: lakeStationsViewModel.lakes,
                                      reloadToken: $spotReloadToken) { station, date in
                        lakeStationsViewModel.selectedDate = date
                        viewModel.selectedDate = date
                        lakeStationsViewModel.selectStation(station)
                        spotLink = nil
                    }
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
                }
        }
    }
    
    @MainActor
    private func loadWidgetDataInBackground() async {
        print("🚀 App went to background - loading widget data...")
        
        // Check if we have favorite stations
        let favorites = FavoriteStationsManager.shared.favorites
        if favorites.isEmpty {
            print("🚀 No favorite stations - skipping widget data load")
            return
        }
        
        // Check when data was last refreshed
        let userDefaults = UserDefaults(suiteName: "group.com.federi.Next-Wave")
        let lastRefresh = userDefaults?.object(forKey: "last_data_refresh") as? Date
        let timeAgo = abs(lastRefresh?.timeIntervalSinceNow ?? 86400) // Default to 24h ago
        
        // Load widget data if it's old (> 30 minutes) or doesn't exist
        if timeAgo > 1800 { // 30 minutes
            print("🚀 Widget data is \(Int(timeAgo/60)) minutes old - refreshing...")
            await FavoriteStationsManager.shared.loadDepartureDataForWidgets()
            print("🚀 Widget data refresh completed")
        } else {
            print("🚀 Widget data is fresh (\(Int(timeAgo/60)) minutes old) - skipping refresh")
        }
    }
    
    private func handleDeepLink(_ url: URL) {
        print("🔗 Deep link received: \(url)")
        
        switch DeepLink.parse(url) {
        case .station(let uic, let name, let date):
            openStation(uic: uic, name: name, date: date)
        case .spot(let spot):
            Task { @MainActor in
                // The sheet needs the stations to name and open the nearest one
                if lakeStationsViewModel.lakes.isEmpty { await lakeStationsViewModel.loadLakes() }
                present(spot)
            }
        case nil:
            print("🔗 Unsupported deep link: \(url)")
        }
    }
    
    /// With a spot sheet already up, `sheet(item:)` swaps it for another spot by itself;
    /// the same spot is loaded again. The root sheet can't show while something else is up
    /// (docks, navigation rules), so that is dismissed first.
    @MainActor
    private func present(_ spot: SpotLink) {
        if let shown = spotLink {
            if shown.id == spot.id {
                spotReloadToken += 1
            } else {
                spotLink = spot
            }
            return
        }
        let root = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }
            .first
        guard let root, root.presentedViewController != nil else {
            spotLink = spot
            return
        }
        root.dismiss(animated: true) {
            spotLink = spot
        }
    }
    
    /// Selects the station with the given uic (which wins) or name.
    private func openStation(uic stationUIC: String?, name stationName: String?, date: Date?) {
        // Shared station links (by uic) always open today's departures
        let targetDate = date ?? (stationUIC != nil ? Date() : nil)
        
        print("🔗 Opening station: \(stationUIC ?? stationName ?? "")" + (targetDate != nil ? " on \(targetDate!)" : ""))
        
        // Find the station and select it
        Task { @MainActor in
            if lakeStationsViewModel.lakes.isEmpty { await lakeStationsViewModel.loadLakes() }
            
            let station = stationUIC.flatMap { lakeStationsViewModel.station(withUIC: $0) }
                ?? stationName.flatMap { name in
                    lakeStationsViewModel.lakes.lazy.flatMap { $0.stations }.first { $0.name == name }
                }
            
            guard let station else {
                // Unknown station: the app simply stays where it is
                print("🔗 Station not found: \(stationUIC ?? stationName ?? "")")
                return
            }
            print("🔗 Found station: \(station.name) with ID: \(station.id)")
            
            // Set the target date if provided (ContentView/DateSelectionView sync from the view model)
            if let targetDate = targetDate {
                print("🔗 Setting date to: \(targetDate)")
                lakeStationsViewModel.selectedDate = targetDate
                viewModel.selectedDate = targetDate
            }
            
            // Select the station (this will trigger departure loading)
            lakeStationsViewModel.selectStation(station)
        }
    }
    
    private func requestNotificationPermissions() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in
        }
    }
}
