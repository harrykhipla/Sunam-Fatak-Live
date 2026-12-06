import SwiftUI
struct Gate: Decodable, Identifiable { let id:String; let name:String; let status:String; let observedAt:String? }
struct GateResponse: Decodable { let gates:[Gate] }
struct Train: Decodable { let number:String?; let name:String?; let status:String?; let arrival:String?; let departure:String?; let delay:Int? }
struct Board: Decodable { let ok:Bool; let fetchedAt:String?; let trains:[Train]?; let error:String? }
@main struct SunamFatakLive: App { var body: some Scene { WindowGroup { Dashboard() } } }
struct Dashboard: View {
 @State private var gates:[Gate]=[]
 @State private var board:Board?
 @State private var trainError="Loading train information…"
 @State private var error="Loading gate status…"
 let base=URL(string:"https://sunam-fatak-live.onrender.com")!
 func request(_ path:String) -> URLRequest { var r=URLRequest(url:URL(string:"https://sunam-fatak-live.onrender.com/"+path)!); r.cachePolicy = .reloadIgnoringLocalCacheData; r.timeoutInterval=90; return r }
 var body: some View { NavigationStack { ScrollView { VStack(alignment:.leading,spacing:16) {
 Text("ਸੁਨਾਮ ਫਾਟਕ ਲਾਈਵ").font(.title2)
 if gates.isEmpty { Text(error).foregroundStyle(.secondary) }
 ForEach(gates) { gate in HStack(spacing:18) { Circle().fill(gate.status == "open" ? Color.green : gate.status == "closed" ? Color.red : Color.gray).frame(width:52,height:52)
 VStack(alignment:.leading) { Text(gate.name).font(.headline); Text(gate.status == "open" ? "Reported open" : gate.status == "closed" ? "Reported closed" : "Unknown").font(.title2.bold()); Text(gate.observedAt ?? "No verified observation").font(.caption).foregroundStyle(.secondary) }; Spacer() }.padding().background(.thinMaterial,in:RoundedRectangle(cornerRadius:20)) }
 Text("Train information · SFMU").font(.headline); Button("Refresh now") { Task { await refresh() } }
 if let board { if board.ok { Text("Fetched: "+(board.fetchedAt ?? "Unknown")+" · UTC · cached up to one hour").font(.caption); if (board.trains ?? []).isEmpty { Text("No trains returned") }; ForEach(Array((board.trains ?? []).enumerated()),id:\.offset) { item in VStack(alignment:.leading) { Text([item.element.number,item.element.name].compactMap{$0}.joined(separator:" · ")); Text(item.element.status == "cancelled" ? "Cancelled" : "Arrival: "+(item.element.arrival ?? "Unknown")).font(.caption); if let delay=item.element.delay { Text(delay < 0 ? "\(-delay) min early" : "\(delay) min late").font(.caption) } } } } else { Text(board.error ?? "Feed unavailable") } } else { Text(trainError) }
 Text("Journey planning only. Always obey physical railway barriers and signals. Train data is not gate status.").font(.footnote).foregroundStyle(.secondary)
 }.padding() }.navigationTitle("Sunam Fatak Live").refreshable { await refresh() }.task { while !Task.isCancelled { await refresh(); try? await Task.sleep(for:.seconds(15)) } } } }
 @MainActor func refresh() async { do { let (data,response)=try await URLSession.shared.data(for:request("api/status")); guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }; gates=try JSONDecoder().decode(GateResponse.self,from:data).gates } catch { gates=[]; self.error="Gate status unavailable" }; do { let (data,response)=try await URLSession.shared.data(for:request("api/trains")); guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }; board=try JSONDecoder().decode(Board.self,from:data) } catch { board=nil; trainError=error.localizedDescription } }
}