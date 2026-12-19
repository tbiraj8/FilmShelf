import WidgetKit
import SwiftUI

struct Entry:TimelineEntry { let date:Date }
struct Provider:TimelineProvider {
    func placeholder(in context:Context)->Entry {Entry(date:Date())}
    func getSnapshot(in context:Context,completion:@escaping (Entry)->Void) {completion(placeholder(in:context))}
    func getTimeline(in context:Context,completion:@escaping (Timeline<Entry>)->Void) {
        completion(Timeline(entries:[placeholder(in:context)],policy:.never))
    }
}

struct ShortcutView:View {
    @Environment(\.widgetFamily) var family
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            Label("FILMSHELF",systemImage:"camera.aperture").font(.caption.monospaced().bold()).tracking(1)
            if family == .systemSmall {
                Spacer()
                Image(systemName:"heart.fill").font(.title).foregroundStyle(.orange)
                Text("Favorites").font(.system(.title3,design:.serif,weight:.bold))
            } else {
                HStack(spacing:8) {
                    item("Favorites","heart.fill","favorites")
                    item("Camera","camera","camera")
                    item("Ideas","sun.max","suggestions")
                }
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
        .containerBackground(for:.widget){Color(red:0.14,green:0.13,blue:0.11)}
        .foregroundStyle(.white)
        .widgetURL(URL(string:"filmshelf://favorites"))
    }
    func item(_ name:String,_ icon:String,_ path:String)->some View {
        Link(destination:URL(string:"filmshelf://"+path)!) {
            VStack(spacing:8){
                Image(systemName:icon).font(.title2).foregroundStyle(.orange)
                Text(name).font(.caption.bold()).minimumScaleFactor(0.75)
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(.white.opacity(0.1),in:RoundedRectangle(cornerRadius:14))
        }
    }
}

@main struct FilmShelfWidget:Widget {
    var body:some WidgetConfiguration {
        StaticConfiguration(kind:"FilmShelfShortcuts",provider:Provider()){_ in ShortcutView()}
            .configurationDisplayName("FilmShelf")
            .description("Open your favorite recipes, camera settings or suggestions.")
            .supportedFamilies([.systemSmall,.systemMedium])
    }
}
