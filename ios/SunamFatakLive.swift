import SwiftUI
import UserNotifications
struct Gate: Decodable, Identifiable { let id:String; let name:String; let status:String; let observedAt:String? }
struct GateResponse: Decodable { let gates:[Gate] }
struct Train: Decodable { let number:String?; let name:String?; let status:String?; let arrival:String?; let departure:String?; let delay:Int? }
struct AdvisoryTrain: Decodable { let number:String; let name:String; let arrival:String; let minutesToStation:Int }
struct CrossingIntelligence: Decodable { let kind:String; let ageSeconds:Int?; let trains:[AdvisoryTrain]; let gates:[Gate] }
struct Board: Decodable { let ok:Bool; let fetchedAt:String?; let trains:[Train]?; let error:String? }
@main struct SunamFatakLive: App { var body: some Scene { WindowGroup { Dashboard() } } }
struct Dashboard: View {
 @AppStorage("trainAlerts") private var trainAlerts=false
 @AppStorage("gateAlerts") private var gateAlerts=false
 @AppStorage("alertSound") private var alertSound=true
 @AppStorage("leadMinutes") private var leadMinutes=15
 @State private var showSettings=false
 @State private var permission="Not checked"
 @State private var sent=Set<String>()
 @State private var prior:[String:String]=[:]
 @State private var refreshing=false
 @State private var filter="All"
 @State private var expanded=Set<String>()
 @State private var details:[String:String]=[:]
 @State private var showPassed=Set<String>()
 @MainActor func loadDetail(_ n:String) async { guard !n.isEmpty else { return }; details[n]="Loading provider data…"; do { let (data,response)=try await URLSession.shared.data(for:request("api/train-detail/"+n)); guard let obj=try JSONSerialization.jsonObject(with:data) as? [String:Any] else { throw URLError(.cannotParseResponse) }; if obj["ok"] as? Bool == true, let payload=obj["data"] { let bytes=try JSONSerialization.data(withJSONObject:payload,options:[.prettyPrinted,.sortedKeys,.fragmentsAllowed]); details[n]=String(data:bytes,encoding:.utf8) ?? "Unavailable" } else { details[n]=obj["error"] as? String ?? "Provider unavailable (HTTP \((response as? HTTPURLResponse)?.statusCode ?? 0))" } } catch { details[n]=error.localizedDescription } }
 var visibleTrains:[Train] { (board?.trains ?? []).filter { filter == "All" || (filter == "Upcoming" ? $0.status == "upcoming" : $0.status == "cancelled") } }
 @MainActor func authorize() async {
  do { let ok=try await UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.sound,.badge]); permission=ok ? "Allowed" : "Denied in iOS Settings" } catch { permission=error.localizedDescription }
 }
 @MainActor func alert(_ key:String,_ title:String,_ body:String) async {
  guard !sent.contains(key) else { return }
  let center=UNUserNotificationCenter.current()
  let settings=await center.notificationSettings()
  guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
  let content=UNMutableNotificationContent(); content.title=title; content.body=body
  if alertSound { content.sound = .default }
  do { try await center.add(UNNotificationRequest(identifier:key,content:content,trigger:UNTimeIntervalNotificationTrigger(timeInterval:1,repeats:false))); sent.insert(key) } catch { permission=error.localizedDescription }
 }
 @MainActor func checkAlerts() async {
  if trainAlerts { for x in nearby { if let a=date(x.arrival ?? x.departure),a.timeIntervalSinceNow>=0,a.timeIntervalSinceNow<=Double(leadMinutes*60) { await alert("train-"+(x.number ?? "")+"-"+(x.arrival ?? ""),"Train advisory", (x.name ?? "Train")+" expected near Sunam station. Gate position unconfirmed.") } } }
  for g in gates { if gateAlerts,let old=prior[g.id],old != g.status,["open","closed"].contains(g.status) { await alert(g.id+"-"+(g.observedAt ?? ""),g.name,"Reported "+g.status+". Always obey physical signals.") }; prior[g.id]=g.status }
 }
 var settingsView: some View { NavigationStack { Form {
  Section("Notifications") { Toggle("Approaching train alerts",isOn:$trainAlerts); Toggle("Verified gate changes",isOn:$gateAlerts); Toggle("Sound",isOn:$alertSound); Picker("Train warning lead time",selection:$leadMinutes) { Text("5 minutes").tag(5); Text("10 minutes").tag(10); Text("15 minutes").tag(15) }; Button("Allow notifications") { Task { await authorize() } }; Text(permission).font(.caption) }
  Section("Availability") { Text("Alerts are evaluated while the app is active. Background push is not connected. Train alerts require fresh data; gate alerts require verified reports.") }
 }.navigationTitle("Alert settings").toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { showSettings=false } } }.task { let s=await UNUserNotificationCenter.current().notificationSettings(); permission=s.authorizationStatus == .authorized ? "Allowed" : "Permission not granted" } } }

 func date(_ s:String?) -> Date? { guard let s else { return nil }; let f=ISO8601DateFormatter(); f.formatOptions=[.withInternetDateTime,.withFractionalSeconds]; return f.date(from:s) ?? ISO8601DateFormatter().date(from:s) }
 var nearby:[Train] { guard let b=board,b.ok,let t=date(b.fetchedAt),Date().timeIntervalSince(t)>=0,Date().timeIntervalSince(t)<300 else { return [] }; return (b.trains ?? []).filter { x in guard x.status == "upcoming" || x.status == "at-station",let a=date(x.arrival ?? x.departure) else { return false }; return abs(a.timeIntervalSinceNow)<900 } }
 func localTime(_ s:String?) -> String { guard let d=date(s) else { return s ?? "Unknown" }; let f=DateFormatter(); f.timeZone=TimeZone(identifier:"Asia/Kolkata"); f.dateFormat="h:mm a"; return f.string(from:d)+" IST" }
 @State private var gates:[Gate]=[]
 @State private var board:Board?
 @State private var intelligence:CrossingIntelligence?
 @State private var trainError="Loading train information…"
 @State private var error="Loading gate status…"
 let base=URL(string:"https://sunam-fatak-live.onrender.com")!
 func request(_ path:String) -> URLRequest { var r=URLRequest(url:URL(string:"https://sunam-fatak-live.onrender.com/"+path)!); r.cachePolicy = .reloadIgnoringLocalCacheData; r.timeoutInterval=90; return r }
 var body: some View { NavigationStack { ScrollView { VStack(alignment:.leading,spacing:16) {
 VStack(alignment:.leading,spacing:12) { HStack { Image(systemName:"tram.fill").font(.largeTitle); Spacer(); Button { showSettings=true } label: { Image(systemName:"bell.badge").font(.title2).padding(10).background(.white.opacity(0.18),in:Circle()) } }; Text("ਸੁਨਾਮ ਫਾਟਕ ਲਾਈਵ").font(.title2.bold()); Text("Sunam • Railway travel advisory").font(.subheadline); HStack { Image(systemName:refreshing ? "arrow.triangle.2.circlepath" : "clock"); Text(refreshing ? "Refreshing…" : "Feed updated "+localTime(board?.fetchedAt)).font(.caption) } }.foregroundStyle(.white).padding(20).frame(maxWidth:.infinity,alignment:.leading).background(LinearGradient(colors:[Color.indigo,Color.teal],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:26))
 VStack(alignment:.leading,spacing:8) { Text("Station-area train advisory").font(.headline); if !nearby.isEmpty { Label("Train expected near Sunam station",systemImage:"exclamationmark.triangle.fill").foregroundStyle(.orange); ForEach(Array(nearby.enumerated()),id:\.offset) { item in Text((item.element.name ?? "Train")+" · "+localTime(item.element.arrival ?? item.element.departure)).font(.subheadline) } } else { Text("No fresh approaching-train estimate available").foregroundStyle(.secondary) }; Text("Station estimate only. Neither crossing is confirmed open or closed. Freight and other trains may be missing.").font(.caption) }.padding().background(.thinMaterial,in:RoundedRectangle(cornerRadius:16))
 crossingAdvisory
 if gates.isEmpty { Text(error).foregroundStyle(.secondary) }
 ForEach(gates) { gate in HStack(spacing:18) { Image(systemName:gate.status == "open" ? "checkmark.circle.fill" : gate.status == "closed" ? "xmark.circle.fill" : "questionmark.circle.fill").font(.system(size:46)).foregroundStyle(gate.status == "open" ? Color.green : gate.status == "closed" ? Color.red : Color.gray)
 VStack(alignment:.leading) { Text(gate.name).font(.headline); Text(gate.status == "open" ? "Reported open" : gate.status == "closed" ? "Reported closed" : "Unknown").font(.title2.bold()); Text(gate.observedAt ?? "No verified observation").font(.caption).foregroundStyle(.secondary) }; Spacer() }.padding().background(.thinMaterial,in:RoundedRectangle(cornerRadius:20)) }
 HStack { Label("Live train tracker",systemImage:"train.side.front.car").font(.title2.bold()); Spacer(); Text("SFMU").font(.caption.bold()).padding(8).background(.thinMaterial,in:Capsule()) }; Picker("Filter trains",selection:$filter) { Text("All").tag("All"); Text("Upcoming").tag("Upcoming"); Text("Cancelled").tag("Cancelled") }.pickerStyle(.segmented); Label("Auto refresh every 10 seconds",systemImage:"arrow.clockwise").font(.caption).foregroundStyle(.secondary); Text("Refresh checks the server cache. Expand a train to see its last reported station and approaching station. Provider data may be cached.").font(.caption).foregroundStyle(.secondary); Button("Refresh now") { Task { await refresh() } }
 if let board { if board.ok { Text("Fetched: "+localTime(board.fetchedAt)+" · cached feed; may be stale").font(.caption); if (board.trains ?? []).isEmpty { Text("No trains returned") }; ForEach(Array(visibleTrains.enumerated()),id:\.offset) { item in trainCard(item.element) } } else { Text(board.error ?? "Feed unavailable") } } else { Text(trainError) }
 Text("Journey planning only. Always obey physical railway barriers and signals. Train data is not gate status.").font(.footnote).foregroundStyle(.secondary)
 }.padding() }.background(Color(uiColor:.systemGroupedBackground)).navigationTitle("Sunam Fatak Live").navigationBarTitleDisplayMode(.inline).sheet(isPresented:$showSettings) { settingsView }.refreshable { await refresh() }.task { while !Task.isCancelled { await refresh(); try? await Task.sleep(for:.seconds(10)) } } } }
 func trainCard(_ x:Train) -> some View {
 let key=(x.number ?? "")+"-"+(x.arrival ?? "")
 return VStack(alignment:.leading,spacing:12) {
 Button { withAnimation(.easeInOut(duration:0.2)) { if expanded.contains(key) { expanded.remove(key) } else { expanded.insert(key); if x.status != "cancelled", details[x.number ?? ""] == nil { Task { await loadDetail(x.number ?? "") } } } } } label: {
 HStack(alignment:.top) { Image(systemName:"train.side.front.car").font(.title2).foregroundStyle(.teal).padding(10).background(Color.teal.opacity(0.12),in:RoundedRectangle(cornerRadius:12)); VStack(alignment:.leading,spacing:4) { Text(x.number ?? "Train").font(.caption.bold()).foregroundStyle(.secondary); Text(x.name ?? "Unknown train").font(.headline).foregroundStyle(.primary) }; Spacer(); Image(systemName:expanded.contains(key) ? "chevron.up" : "chevron.down").foregroundStyle(.secondary) }
 }.buttonStyle(.plain)
 HStack { VStack(alignment:.leading) { Text("SUNAM ARRIVAL").font(.caption2).foregroundStyle(.secondary); Text(x.status == "cancelled" ? "Cancelled" : localTime(x.arrival)).font(.title3.bold()) }; Spacer(); if let delay=x.delay { Text(delay == 0 ? "On time" : delay < 0 ? "\(-delay) min early" : "\(delay) min late").font(.caption.bold()).padding(8).background(Color.orange.opacity(0.12),in:Capsule()) } }
 if expanded.contains(key) { Divider(); Label("Departure: "+localTime(x.departure),systemImage:"clock"); Button { Task { await loadDetail(x.number ?? "") } } label: { Label("Refresh train tracking",systemImage:"arrow.clockwise") }; if let detail=details[x.number ?? ""] { trackingView(detail, x) }; Text("Source: cached railway station feed").foregroundStyle(.secondary) }
 }.font(.subheadline).padding(16).frame(maxWidth:.infinity,alignment:.leading).background(Color(uiColor:.secondarySystemGroupedBackground),in:RoundedRectangle(cornerRadius:20))
 }
 @ViewBuilder func trackingView(_ raw:String,_ train:Train) -> some View {
 if let data=raw.data(using:.utf8), let p=(try? JSONSerialization.jsonObject(with:data)) as? [String:Any] {
 VStack(alignment:.leading,spacing:14) {
 Label("Station tracking",systemImage:"point.topleft.down.to.point.bottomright.curvepath").font(.headline)
 HStack { Text("Last reported position").font(.caption).foregroundStyle(.secondary); Spacer(); if let confidence=p["confidence"] as? String { Text(confidence.capitalized+" confidence").font(.caption2).foregroundStyle(.secondary) } }
 HStack(alignment:.top,spacing:12) {
 VStack(spacing:0) { Image(systemName:"train.side.front.car").foregroundStyle(.teal).frame(height:32); Rectangle().fill(Color.teal.opacity(0.4)).frame(width:3,height:34); Image(systemName:"circle.dotted").foregroundStyle(.orange).frame(height:32) }
 VStack(alignment:.leading,spacing:18) {
 VStack(alignment:.leading) { Text(p["current_station_name"] as? String ?? "Unknown station").font(.headline); Text("Last reported station · "+(p["current_station_code"] as? String ?? "—")).font(.caption).foregroundStyle(.secondary) }
 VStack(alignment:.leading) { Text(p["approaching_station_name"] as? String ?? "Not reported").font(.headline); Text("Approaching station · "+(p["approaching_station_code"] as? String ?? "—")).font(.caption).foregroundStyle(.secondary) }
 }
 Spacer()
 }
 Divider()
 HStack { VStack(alignment:.leading) { Text("SUNAM ARRIVAL").font(.caption2).foregroundStyle(.secondary); Text(localTime(train.arrival)).font(.headline) }; Spacer(); if let d=p["delay_minutes"] as? Int { Text(d == 0 ? "On time" : d > 0 ? "\(d) min late" : "\(-d) min early").font(.caption.bold()).foregroundStyle(d > 0 ? Color.orange : Color.teal) } }
 if let km=p["distance_covered_km"] as? NSNumber { Label("\(km.stringValue) km covered",systemImage:"road.lanes").font(.caption) }
 routeList(p, train)
 Text("RailCore · Last reported data, not continuous GPS. Times may be cached.").font(.caption2).foregroundStyle(.secondary)
 }.padding(12).background(Color.teal.opacity(0.06),in:RoundedRectangle(cornerRadius:14))
 } else { Text(raw).font(.caption).foregroundStyle(.secondary) }
 }
 @ViewBuilder func routeList(_ p:[String:Any],_ train:Train) -> some View {
 if let stations=p["stations"] as? [[String:Any]], !stations.isEmpty {
 let ordered=stations.sorted { ($0["sequence"] as? Int ?? 0) < ($1["sequence"] as? Int ?? 0) }
 let current=ordered.firstIndex { ($0["station_code"] as? String) == (p["current_station_code"] as? String) && p["current_station_code"] != nil }
 let key=train.number ?? ""
 Divider()
 Text("Complete station route").font(.headline)
 if let current, current > 0 {
 Button { if showPassed.contains(key) { showPassed.remove(key) } else { showPassed.insert(key) } } label: { Label(showPassed.contains(key) ? "Hide passed stations" : "Show \(current) passed stations",systemImage:"chevron.up.chevron.down") }.font(.caption)
 }
 ForEach(Array(ordered.enumerated()),id:\.offset) { item in
 if current == nil || item.offset >= (current ?? 0) || showPassed.contains(key) {
 stationRow(item.element,passed:current.map { item.offset < $0 } ?? false,active:current == item.offset)
 }
 }
 } else { Text("Full station route unavailable from provider").font(.caption).foregroundStyle(.secondary) }
 }
 func stationRow(_ s:[String:Any],passed:Bool,active:Bool) -> some View {
 let code=s["station_code"] as? String ?? ""
 let sunam=code == "SFMU"
 let basis=s["timing_basis"] as? String ?? ""
 let expected=s["eta"] as? String ?? s["etd"] as? String
 let scheduled=s["scheduled_arrival"] as? String ?? s["scheduled_departure"] as? String
 return HStack(alignment:.top,spacing:10) {
 VStack(spacing:0) { Image(systemName:active ? "train.side.front.car" : passed ? "checkmark.circle.fill" : "circle").foregroundStyle(active || sunam ? Color.teal : Color.secondary); Rectangle().fill(Color.secondary.opacity(0.25)).frame(width:2,height:38) }
 VStack(alignment:.leading,spacing:4) {
 Text((s["station_name"] as? String ?? code)+" ("+code+")").font(.subheadline.bold())
 Text(active ? "Last reported station" : passed ? "Passed" : (s["stop_type"] as? String == "PASSING" ? "Pass through" : "Upcoming")).font(.caption2).foregroundStyle(.secondary)
 if let scheduled { Text("Scheduled "+localTime(scheduled)).font(.caption2).foregroundStyle(.secondary) }
 }
 Spacer()
 VStack(alignment:.trailing,spacing:4) {
 Text(basis == "cancelled" ? "Cancelled" : localTime(expected)).font(.caption.bold())
 if !basis.isEmpty { Text(basis.capitalized).font(.caption2).foregroundStyle(.secondary) }
 if let delay=s["delay_arrival_minutes"] as? Int { Text(delay == 0 ? "On time" : delay > 0 ? "\(delay)m late" : "\(-delay)m early").font(.caption2).foregroundStyle(delay > 0 ? Color.orange : Color.teal) }
 }
 }.padding(8).background(sunam ? Color.teal.opacity(0.14) : Color.clear,in:RoundedRectangle(cornerRadius:10))
 }
 var crossingAdvisory: some View {
 VStack(alignment:.leading,spacing:12) {
 Label("Crossing intelligence",systemImage:"exclamationmark.triangle").font(.headline)
 if let info=intelligence {
 if info.kind == "possible_delays" {
 Label("Possible station-area delays",systemImage:"clock.badge.exclamationmark").foregroundStyle(.orange).font(.headline)
 ForEach(Array(info.trains.enumerated()),id:\.offset) { item in
 HStack { Text(item.element.name); Spacer(); Text(localTime(item.element.arrival)).bold() }.font(.caption)
 }
 } else { Text(info.kind == "unavailable" ? "Recent railway data unavailable" : "No approaching train reported in advisory window").font(.subheadline).foregroundStyle(.secondary) }
 if let age=info.ageSeconds { Text("Server fetch age: \(age/60) min").font(.caption2).foregroundStyle(.secondary) }
 } else { Text("Crossing intelligence unavailable").font(.subheadline).foregroundStyle(.secondary) }
 Text("Station-area advisory only; crossing-specific closure and reopening times are not verified. Freight trains may be absent. Always obey physical barriers and signals.").font(.caption).foregroundStyle(.secondary)
 }.padding(16).frame(maxWidth:.infinity,alignment:.leading).background(Color.orange.opacity(0.08),in:RoundedRectangle(cornerRadius:20))
 }
 @MainActor func refresh() async { guard !refreshing else { return }; refreshing=true; defer { refreshing=false }; do { let (data,response)=try await URLSession.shared.data(for:request("api/status")); guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }; gates=try JSONDecoder().decode(GateResponse.self,from:data).gates } catch { gates=[]; self.error="Gate status unavailable" }; do { let (data,response)=try await URLSession.shared.data(for:request("api/trains")); guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }; board=try JSONDecoder().decode(Board.self,from:data) } catch { board=nil; trainError=error.localizedDescription }; do { let (data,response)=try await URLSession.shared.data(for:request("api/intelligence")); guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }; let info=try JSONDecoder().decode(CrossingIntelligence.self,from:data); intelligence=info; gates=info.gates } catch { intelligence=nil }; await checkAlerts() }
}