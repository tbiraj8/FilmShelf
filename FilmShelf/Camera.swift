import SwiftUI
import ImageCaptureCore

@MainActor final class USBDiscovery:NSObject,ObservableObject,@preconcurrency ICDeviceBrowserDelegate {
    private let browser=ICDeviceBrowser()
    @Published var message="Not connected"
    @Published var busy=false
    @Published var camera:ICCameraDevice?
    @Published var last:Preview?
    @Published var readings = [Int:Preview]()
    @Published var archives = [CameraBackup]()
    func file(_ archive:CameraBackup) -> URL {
        URL.documentsDirectory.appending(path:"Banks-\(archive.id).json")
    }
    private var tx=0
    private var epoch=UUID()
    var backupFile:URL {URL.documentsDirectory.appending(path:"LatestSlotBackup.json")}
    override init() {
        super.init()
        last=try? JSONDecoder().decode(Preview.self,from:Data(contentsOf:backupFile))
        let files = (try? FileManager.default.contentsOfDirectory(at: .documentsDirectory, includingPropertiesForKeys:nil)) ?? []
        archives = files.filter{$0.lastPathComponent.hasPrefix("Banks-")}.compactMap {
            try? JSONDecoder().decode(CameraBackup.self,from:Data(contentsOf:$0))
        }.sorted{$0.date > $1.date}
    }
    func discover(){
        guard !busy else {return}
        browser.delegate=self
        if browser.isBrowsing {browser.stop()}
        camera=nil;readings=[:]
        message="Waiting for permission…"
        browser.requestContentsAuthorization { [weak self] status in
            DispatchQueue.main.async {
                guard let self else {return}
                guard status == .authorized else {self.message="Allow access to external camera contents in Settings.";return}
                self.browser.requestControlAuthorization { [weak self] status in
                    DispatchQueue.main.async {
                        guard let self else {return}
                        guard status == .authorized else {self.message="Allow Camera access in Settings.";return}
                        self.message="Looking for the X100VI…"
                        self.browser.start()
                    }
                }
            }
        }
    }
    func deviceBrowser(_ browser:ICDeviceBrowser,didAdd device:ICDevice,moreComing:Bool){
        guard let body=device as? ICCameraDevice else {return}
        if body.usbVendorID==0x04CB && camera==nil {
            epoch=UUID();camera=body;readings=[:];message=body.name ?? "Fujifilm connected"
        } else if camera==nil {message="Check that a Fujifilm camera is connected over USB."}
    }
    func deviceBrowser(_ browser:ICDeviceBrowser,didRemove device:ICDevice,moreGoing:Bool){
        if device === camera { epoch=UUID();camera=nil;readings=[:];message="Camera disconnected" }
    }
    private func connected<T>(_ work:(BankSession) async throws -> T) async throws ->T {
        guard let body=camera,!busy else {throw TransferError("Connect the X100VI first.")}
        guard body.capabilities.contains(ICDeviceCapability.cameraDeviceCanAcceptPTPCommands.rawValue) else {throw TransferError("PTP unavailable. Check USB connection mode.")}
        busy=true
        let id=epoch
        UIApplication.shared.isIdleTimerDisabled=true
        defer {
            busy=false
            UIApplication.shared.isIdleTimerDisabled=false
        }
        if !body.hasOpenSession {
            try await withCheckedThrowingContinuation { (cont:CheckedContinuation<Void,Error>) in
                body.requestOpenSession(options:nil){ error in
                    if let error {cont.resume(throwing:error)} else {cont.resume()}
                }
            }
        }
        defer { body.requestCloseSession() }
        let session=BankSession { [self] op,key,payload in
            guard id==epoch,body===camera,UIApplication.shared.applicationState == .active else {throw TransferError("Connection interrupted. Check the slot before retrying.")}
            tx+=1
            let packet=PTP.packet(op,key,tx)
            return try await withCheckedThrowingContinuation { cont in
                body.requestSendPTPCommand(packet,outData:payload){data,response,error in
                    do {
                        if let error {throw error}
                        try PTP.check(response,key)
                        cont.resume(returning:data)
                    } catch {cont.resume(throwing:error)}
                }
            }
        }
        return try await work(session)
    }
    private func archive(_ session:BankSession,matching:CameraInfo? = nil) async throws {
        let copy = try await session.snapshotAll()
        if let matching, copy.slots.first?.info != matching {throw TransferError("The camera changed. Review again.")}
        try JSONEncoder().encode(copy).write(to:file(copy),options:.atomic)
        archives.insert(copy,at:0)
        for snapshot in copy.slots { readings[snapshot.slot]=snapshot }
    }
    func refresh(_ slot:Int? = nil) async throws {
        try await connected { session in
            if let slot {readings[slot] = try await session.snapshot(slot)}
            else {try await archive(session)}
        }
    }
    func transfer(_ slot:Int,_ plan:Plan,_ expected:Preview?,matching:CameraInfo? = nil) async throws -> Preview {
        try await connected { session in
            if let expected {
                guard matching == nil || matching == expected.info else {throw TransferError("Wrong camera or firmware.")}
                try await archive(session,matching:expected.info)
                readings[slot]=nil
            }
            let result = try await session.run(slot:slot,plan:plan,expected:expected){ snapshot in
                let json=try JSONEncoder().encode(snapshot)
                try json.write(to:URL.documentsDirectory.appending(path:"Slot-\(UUID().uuidString).json"),options:.atomic)
                try json.write(to:backupFile,options:.atomic)
                last=snapshot
            }
            guard matching == nil || matching == result.info else {throw TransferError("Connect the camera and firmware used for this backup.")}
            if expected == nil {readings[slot]=result}
            else {readings[slot]=try await session.snapshot(slot)}
            return result
        }
    }
}
struct CameraView:View {
    @EnvironmentObject var usb:USBDiscovery
    var body:some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment:.leading,spacing:16){
                        Image(systemName:"camera").font(.system(size:42))
                        Text("Fujifilm X100VI").font(.system(.title,design:.serif,weight:.bold))
                        Label(usb.message,systemImage:usb.camera != nil ? "checkmark.circle.fill" : "cable.connector").font(.subheadline)
                    }.padding(.vertical,14)
                    Button("Find USB camera",systemImage:"magnifyingglass"){usb.discover()}
                } footer:{Text("To send a recipe, open it in Library or My shelf and tap Send to camera.")}
                BankManager()
                Section("Connect over USB-C") {
                    Label("Open Network/USB Setting on your camera.",systemImage:"1.circle")
                    Label("Set Connection Mode to USB RAW CONV./BACKUP RESTORE.",systemImage:"2.circle")
                    Label("Connect the camera directly to this iPhone with a data cable, then turn it on.",systemImage:"3.circle")
                    Label("Tap Find USB camera and grant access when prompted.",systemImage:"4.circle")
                }
                if let last=usb.last {
                    Section("Last backup · C\(last.slot) · \(last.slotName)") {
                        Text("Original values before the last transfer. The export includes your camera serial number.")
                        RestoreButton(snapshot:last)
                        ForEach(Plan.order,id:\.self){ k in
                            if let data=last.original[k] { LabeledContent(Plan.labels[k]!,value:Plan.display(k,data)) }
                        }
                        ShareLink("Export backup",item:usb.backupFile)
                    }
                }
            }.scrollContentBackground(.hidden).background(paper).navigationTitle("Camera")
        }
    }
}

struct SendView:View {
    let recipe:Recipe
    let plan:Plan
    let restore:Preview?
    init(recipe:Recipe,slot:Int=1){ self.recipe=recipe;plan=Plan(recipe);restore=nil;_slot=State(initialValue:slot) }
    init(restoring snapshot:Preview) throws {
        recipe=try snapshot.editableRecipe()
        plan=try snapshot.restorePlan()
        restore=snapshot
        _slot=State(initialValue:snapshot.slot)
    }
    @EnvironmentObject var usb:USBDiscovery
    @Environment(\.dismiss) var dismiss
    @State private var slot=1
    @State private var preview:Preview?
    @State private var status=""
    @State private var ask=false
    @State private var success=false
    var body:some View {
        NavigationStack {
            List {
                Section {
                    Text(recipe.name).font(.title3.bold())
                    Label(usb.message,systemImage:"cable.connector")
                    if usb.camera==nil {Button("Find USB camera"){usb.discover()}}
                    Picker("Destination",selection:$slot) {
                        ForEach(1...7,id:\.self){i in Text("C\(i)").tag(i)}
                    }.pickerStyle(.segmented).disabled(restore != nil)
                    if restore != nil {Text("Restore active recipe settings on the original camera. Inactive fields stay unchanged.")}
                } footer:{
                    Text("Experimental USB transfer. First back up the camera with X Acquire. Choose a spare, initialized photo slot. Keep the camera connected until verification finishes.")
                }
                if !status.isEmpty {Section {Text(status).foregroundStyle(success ? Color.green : accent)}}
                if usb.busy {ProgressView("Keep FilmShelf open…")}
                if !plan.issues.isEmpty {
                    Section("Edit before sending") { ForEach(plan.issues,id:\.self){Text($0).foregroundStyle(accent)} }
                } else if !success {
                    if let p=preview {
                        Section("C\(slot) · \(p.slotName) · Firmware \(p.info.firmware)") {
                            if p.differences.isEmpty {Text("Already matches the recipe.")}
                            ForEach(p.differences,id:\.self){k in
                                if let before=p.original[k],let after=p.proposed[k] {
                                    LabeledContent(Plan.labels[k]!,value:Plan.display(k,before)+" → "+Plan.display(k,after)).font(.subheadline)
                                }
                            }
                        }
                        if !p.differences.isEmpty {
                            Button("Send to C\(slot)",role:.destructive){ask=true}
                        }
                    } else {
                        Button("Read C\(slot) and review changes"){run(nil)}.disabled(usb.camera==nil)
                        Section("Proposed settings") {
                            ForEach(Plan.order,id:\.self){key in
                                if let data=plan.writes[key] { LabeledContent(Plan.labels[key]!,value:Plan.display(key,data)) }
                            }
                        }
                    }
                }
                if !plan.manual.isEmpty {Section("Set manually · excluded from USB"){ForEach(plan.manual,id:\.self){Text($0)}}}
            }.disabled(usb.busy).scrollContentBackground(.hidden).background(paper)
            .navigationTitle(restore == nil ? "Send to camera" : "Restore slot").navigationBarTitleDisplayMode(.inline)
            .toolbar {ToolbarItem(placement:.cancellationAction){Button("Close"){dismiss()}.disabled(usb.busy)}}
            .confirmationDialog("Overwrite the listed settings in C\(slot)?",isPresented:$ask,titleVisibility:.visible) {
                Button("Back up and write C\(slot)",role:.destructive){if let preview {run(preview)}}
            } message:{Text("An interrupted transfer can leave partial changes. FilmShelf backs up all seven slots before writing.")}
            .onChange(of:slot){_,_ in preview=nil;status="";success=false}
            .onChange(of:usb.camera){_,_ in preview=nil}
        }.interactiveDismissDisabled(usb.busy)
    }
    func run(_ check:Preview?) {
        Task { @MainActor in
            status=""
            do {
                let result=try await usb.transfer(slot,plan,check,matching:restore?.info)
                if check==nil {preview=result}
                else {success=true;status="Verified C\(slot) on the camera. Disconnect and reselect C\(slot) to check it."}
            } catch {
                preview=nil
                status=error.localizedDescription+(check==nil ? "" : " Settings may be partially changed. Check Camera → Last backup.")
            }
        }
    }
}
