import SwiftUI
struct Gate: Decodable, Identifiable { let id:String; let name:String; let status:String; let observedAt:String? }
struct GateResponse: Decodable { let gates:[Gate] }
struct Train: Decodable { let number:String?; let name:String?; let status:String?; let arrival:String?; let departure:String?; let delay:Int? }
struct Board: Decodable { let ok:Bool; let fetchedAt:String?; let trains:[Train]?; let error:String? }
@main struct SunamFatakLive: App { var body: some Scene { WindowGroup { Dashboard() } } }
struct Dashboard: View {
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
 Text("ਸੁਨਾਮ ਫਾਟਕ ਲਾਈਵ").font(.title2)
 VStack(alignment:.leading,spacing:8) { Text("Station-area train advisory").font(.headline); if !nearby.isEmpty { Label("Train expected near Sunam station",systemImage:"exclamationmark.triangle.fill").foregroundStyle(.orange); ForEach(Array(nearby.enumerated()),id:\.offset) { item in Text((item.element.name ?? "Train")+" · "+localTime(item.element.arrival ?? item.element.departure)).font(.subheadline) } } else { Text("No fresh approaching-train estimate available").foregroundStyle(.secondary) }; Text("Station estimate only. Neither crossing is confirmed open or closed. Freight and other trains may be missing.").font(.caption) }.padding().background(.thinMaterial,in:RoundedRectangle(cornerRadius:16))
 if gates.isEmpty { Text(error).foregroundStyle(.secondary) }
 ForEach(gates) { gate in HStack(spacing:18) { Circle().fill(gate.status == "open" ? Color.green : gate.status == "closed" ? Color.red : Color.gray).frame(width:52,height:52)
 VStack(alignment:.leading) { Text(gate.name).font(.headline); Text(gate.status == "open" ? "Reported open" : gate.status == "closed" ? "Reported closed" : "Unknown").font(.title2.bold()); Text(gate.observedAt ?? "No verified observation").font(.caption).foregroundStyle(.secondary) }; Spacer() }.padding().background(.thinMaterial,in:RoundedRectangle(cornerRadius:20)) }
 Text("Train information · SFMU").font(.headline); Button("Refresh now") { Task { await refresh() } }
 if let board { if board.ok { Text("Fetched: "+localTime(board.fetchedAt)+" · cached feed; may be stale").font(.caption); if (board.trains ?? []).isEmpty { Text("No trains returned") }; ForEach(Array((board.trains ?? []).enumerated()),id:\.offset) { item in VStack(alignment:.leading) { Text([item.element.number,item.element.name].compactMap{$0}.joined(separator:" · ")); Text(item.element.status == "cancelled" ? "Cancelled" : "Arrival: "+localTime(item.element.arrival)).font(.caption); if let delay=item.element.delay { Text(delay < 0 ? "\(-delay) min early" : "\(delay) min late").font(.caption) } } } } else { Text(board.error ?? "Feed unavailable") } } else { Text(trainError) }
 Text("Journey planning only. Always obey physical railway barriers and signals. Train data is not gate status.").font(.footnote).foregroundStyle(.secondary)
 }.padding() }.navigationTitle("Sunam Fatak Live").refreshable { await refresh() }.task { while !Task.isCancelled { await refresh(); try? await Task.sleep(for:.seconds(15)) } } } }
 @MainActor func refresh() async { do { let (data,response)=try await URLSession.shared.data(for:request("api/status")); guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }; gates=try JSONDecoder().decode(GateResponse.self,from:data).gates } catch { gates=[]; self.error="Gate status unavailable" }; do { let (data,response)=try await URLSession.shared.data(for:request("api/trains")); guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }; board=try JSONDecoder().decode(Board.self,from:data) } catch { board=nil; trainError=error.localizedDescription } }
}