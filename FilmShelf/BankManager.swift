import SwiftUI

struct BankManager: View {
    @EnvironmentObject var usb: USBDiscovery
    @State private var status = ""
    @State private var draft: Recipe?
    @State private var selected = 1
    var body: some View {
        Section {
            Button("Read & back up C1–C7", systemImage: "externaldrive") { read(nil) }
                .disabled(usb.camera == nil || usb.busy)
            if usb.busy { ProgressView("Reading camera…") }
            if !status.isEmpty { Text(status).font(.footnote) }
            ForEach(1...7,id:\.self) { number in
                let snapshot = usb.readings[number]
                HStack {
                    Text("C\(number)").font(.headline.monospaced())
                    if let snapshot {
                        Button(snapshot.slotName.isEmpty ? "Edit slot" : snapshot.slotName) {
                            do { selected=number;draft=try snapshot.editableRecipe() }
                            catch {status=error.localizedDescription}
                        }
                    } else { Text("Unread").foregroundStyle(.secondary) }
                    Spacer()
                    Button("Read") {read(number)}.disabled(usb.camera == nil)
                        .accessibilityLabel("Read C\(number)")
                }.buttonStyle(.borderless).disabled(usb.busy)
            }
        } header:{Text("Custom settings")} footer:{
            Text("Reading temporarily selects each slot. Use initialized stills banks. Tap a name to edit. Only supported recipe fields are backed up. Keep a separate Fujifilm backup.")
        }
        .sheet(item:$draft){Editor(recipe:$0,cameraSlot:selected)}
        if !usb.archives.isEmpty {
            Section("Backups on this iPhone") {
                ForEach(usb.archives) { archive in
                    NavigationLink(archive.date.formatted(date:.abbreviated,time:.standard)) {
                        List {
                            Section {
                                ShareLink("Export seven slots",item:usb.file(archive))
                            } footer:{Text("Includes your camera serial number. Review and confirm each slot separately to restore it.")}
                            ForEach(archive.slots,id:\.slot) { snapshot in
                                Section("C\(snapshot.slot) · \(snapshot.slotName)") {
                                    RestoreButton(snapshot:snapshot)
                                    DisclosureGroup("Original settings") {
                                        ForEach(Plan.order,id:\.self) { key in
                                            if let value=snapshot.original[key] {
                                                LabeledContent(Plan.labels[key]!,value:Plan.display(key,value))
                                            }
                                        }
                                    }
                                }
                            }
                        }.navigationTitle("Bank backup")
                    }
                }
            }
        }
    }
    func read(_ slot:Int?) {
        Task {
            do {
                status=""
                try await usb.refresh(slot)
                status = slot.map{"C\($0) read. Tap its name to edit."} ?? "Saved all seven slots on this iPhone."
            } catch {status=error.localizedDescription}
        }
    }
}

struct RestoreButton:View {
    let snapshot:Preview
    @State private var reviewing=false
    var body:some View {
        if let view = try? SendView(restoring:snapshot) {
            Button("Review restore to C\(snapshot.slot)") {reviewing=true}
                .sheet(isPresented:$reviewing) {view}
        } else {
            Text("Automatic restore unavailable for this snapshot. Check the original settings manually.").font(.footnote)
        }
    }
}
