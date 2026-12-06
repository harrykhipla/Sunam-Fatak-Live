import SwiftUI
import UserNotifications
struct Gate: Decodable, Identifiable { let id:String; let name:String; let status:String; let observedAt:String? }
struct GateResponse: Decodable { let gates:[Gate] }
struct Train: Decodable { let number:String?; let name:String?; let status:String?; let arrival:String?; let departure:String?; let delay:Int? }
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
 @State private var trainError="Loading train information…"
 @State private var error="Loading gate status…"
 let base=URL(string:"https://sunam-fatak-live.onrender.com")!
 func request(_ path:String) -> URLRequest { var r=URLRequest(url:URL(string:"https://sunam-fatak-live.onrender.com/"+path)!); r.cachePolicy = .reloadIgnoringLocalCacheData; r.timeoutInterval=90; return r }
 var body: some View { NavigationStack { ScrollView { VStack(alignment:.leading,spacing:16) {
 VStack(alignment:.leading,spacing:12) { HStack { Image(systemName:"tram.fill").font(.largeTitle); Spacer(); Button { showSettings=true } label: { Image(systemName:"bell.badge").font(.title2).padding(10).background(.white.opacity(0.18),in:Circle()) } }; Text("ਸੁਨਾਮ ਫਾਟਕ ਲਾਈਵ").font(.title2.bold()); Text("Sunam • Railway travel advisory").font(.subheadline); HStack { Image(systemName:refreshing ? "arrow.triangle.2.circlepath" : "clock"); Text(refreshing ? "Refreshing…" : "Feed updated "+localTime(board?.fetchedAt)).font(.caption) } }.foregroundStyle(.white).padding(20).frame(maxWidth:.infinity,alignment:.leading).background(LinearGradient(colors:[Color.indigo,Color.teal],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:26))
 VStack(alignment:.leading,spacing:8) { Text("Station-area train advisory").font(.headline); if !nearby.isEmpty { Label("Train expected near Sunam station",systemImage:"exclamationmark.triangle.fill").foregroundStyle(.orange); ForEach(Array(nearby.enumerated()),id:\.offset) { item in Text((item.element.name ?? "Train")+" · "+localTime(item.element.arrival ?? item.element.departure)).font(.subheadline) } } else { Text("No fresh approaching-train estimate available").foregroundStyle(.secondary) }; Text("Station estimate only. Neither crossing is confirmed open or closed. Freight and other trains may be missing.").font(.caption) }.padding().background(.thinMaterial,in:RoundedRectangle(cornerRadius:16))
 if gates.isEmpty { Text(error).foregroundStyle(.secondary) }
 ForEach(gates) { gate in HStack(spacing:18) { Image(systemName:gate.status == "open" ? "checkmark.circle.fill" : gate.status == "closed" ? "xmark.circle.fill" : "questionmark.circle.fill").font(.system(size:46)).foregroundStyle(gate.status == "open" ? Color.green : gate.status == "closed" ? Color.red : Color.gray)
 VStack(alignment:.leading) { Text(gate.name).font(.headline); Text(gate.status == "open" ? "Reported open" : gate.status == "closed" ? "Reported closed" : "Unknown").font(.title2.bold()); Text(gate.observedAt ?? "No verified observation").font(.caption).foregroundStyle(.secondary) }; Spacer() }.padding().background(.thinMaterial,in:RoundedRectangle(cornerRadius:20)) }
 Text("Live train tracker · SFMU").font(.headline); Label("Auto refresh every 10 seconds",systemImage:"arrow.clockwise").font(.caption).foregroundStyle(.secondary); Text("Refresh checks the server cache. GPS positions and station-by-station progress are not available in the current feed.").font(.caption).foregroundStyle(.secondary); Button("Refresh now") { Task { await refresh() } }
 if let board { if board.ok { Text("Fetched: "+localTime(board.fetchedAt)+" · cached feed; may be stale").font(.caption); if (board.trains ?? []).isEmpty { Text("No trains returned") }; ForEach(Array((board.trains ?? []).enumerated()),id:\.offset) { item in VStack(alignment:.leading) { Text([item.element.number,item.element.name].compactMap{$0}.joined(separator:" · ")); Text(item.element.status == "cancelled" ? "Cancelled" : "Arrival: "+localTime(item.element.arrival)).font(.caption); if let delay=item.element.delay { Text(delay < 0 ? "\(-delay) min early" : "\(delay) min late").font(.caption) } } } } else { Text(board.error ?? "Feed unavailable") } } else { Text(trainError) }
 Text("Journey planning only. Always obey physical railway barriers and signals. Train data is not gate status.").font(.footnote).foregroundStyle(.secondary)
 }.padding() }.background(Color(uiColor:.systemGroupedBackground)).navigationTitle("Sunam Fatak Live").navigationBarTitleDisplayMode(.inline).sheet(isPresented:$showSettings) { settingsView }.refreshable { await refresh() }.task { while !Task.isCancelled { await refresh(); try? await Task.sleep(for:.seconds(10)) } } } }
 @MainActor func refresh() async { guard !refreshing else { return }; refreshing=true; defer { refreshing=false }; do { let (data,response)=try await URLSession.shared.data(for:request("api/status")); guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }; gates=try JSONDecoder().decode(GateResponse.self,from:data).gates } catch { gates=[]; self.error="Gate status unavailable" }; do { let (data,response)=try await URLSession.shared.data(for:request("api/trains")); guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }; board=try JSONDecoder().decode(Board.self,from:data) } catch { board=nil; trainError=error.localizedDescription }; await checkAlerts() }
}