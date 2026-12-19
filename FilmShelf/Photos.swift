import SwiftUI
import SafariServices

struct Article: UIViewControllerRepresentable {
    let url:URL
    func makeUIViewController(context:Context)->SFSafariViewController { SFSafariViewController(url:url) }
    func updateUIViewController(_ controller:SFSafariViewController,context:Context) {}
}

struct Thumbnail:View {
    let r:Recipe
    var body:some View {
        if let s=r.photos?.first,let url=URL(string:s) {
            AsyncImage(url:url) { phase in
                if let photo=phase.image {
                    photo.resizable().scaledToFill().frame(width:87,height:78).clipped()
                        .clipShape(RoundedRectangle(cornerRadius:9))
                } else { BoxArt(recipe:r) }
            }.frame(width:87,height:78).accessibilityHidden(true)
        } else {BoxArt(recipe:r).frame(width:87,height:78)}
    }
}

struct Gallery:View {
    let recipe:Recipe
    @State private var index=0
    @State private var full=false
    @State private var retry=UUID()
    var items:[String]{recipe.photos ?? []}
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            Button {full=true} label:{
                photo(items[index],fit:false)
                    .frame(height:215).frame(maxWidth:.infinity).clipped()
                    .overlay(alignment:.bottomTrailing) {
                        Image(systemName:"arrow.up.left.and.arrow.down.right").padding(9).foregroundStyle(.white).background(.black.opacity(0.5),in:Circle()).padding(10)
                    }
                    .clipShape(RoundedRectangle(cornerRadius:14))
            }.buttonStyle(.plain).accessibilityLabel("Show full photo")
            ScrollView(.horizontal,showsIndicators:false) {
                LazyHStack(spacing:7) {
                    ForEach(items.indices,id:\.self){i in
                        Button {index=i;full=true} label:{
                            photo(items[i],fit:false).frame(width:68,height:54).clipped().clipShape(RoundedRectangle(cornerRadius:6))
                                .overlay(RoundedRectangle(cornerRadius:6).stroke(index==i ? accent:.clear,lineWidth:3))
                        }.buttonStyle(.plain).accessibilityLabel("Photo \(i+1) of \(items.count)")
                    }
                }.frame(height:58)
            }
            Text("Fuji X Weekly  ·  \(items.count) article photos").font(.caption).foregroundStyle(.secondary)
            if recipe.name=="Expired Eterna · PRO Neg. Std" {Text("These show the original Eterna version. The alternate has no separate samples.").font(.caption)}
        }.fullScreenCover(isPresented:$full) {
            ZStack {
                Color.black.ignoresSafeArea()
                VStack {
                    HStack {
                        Text(recipe.name).font(.headline).lineLimit(2)
                        Spacer()
                        Button("Done"){full=false}.padding(10)
                    }.padding(.horizontal)
                    TabView(selection:$index) {
                        ForEach(items.indices,id:\.self){i in
                            photo(items[i],fit:true).tag(i)
                        }
                    }.tabViewStyle(.page(indexDisplayMode:.never))
                    HStack {
                        Button {index-=1} label:{Image(systemName:"chevron.left").padding()}.disabled(index==0)
                        Spacer()
                        Text("\(index+1) / \(items.count)").monospacedDigit()
                        Spacer()
                        Button {index+=1} label:{Image(systemName:"chevron.right").padding()}.disabled(index==items.count-1)
                    }.padding(.horizontal)
                    Text("Fuji X Weekly").font(.caption).foregroundStyle(.secondary)
                }.foregroundStyle(.white)
            }.preferredColorScheme(.dark)
        }
    }
    func photo(_ s:String,fit:Bool)->some View {
        GeometryReader { proxy in
            AsyncImage(url:URL(string:s)){phase in
                if let image=phase.image {
                    image.resizable().aspectRatio(contentMode:fit ? .fit:.fill)
                } else if phase.error != nil {
                    if fit { Button("Photo unavailable · Retry"){retry=UUID()} }
                    else { Image(systemName:"photo").foregroundStyle(.secondary) }
                } else {ProgressView()}
            }.id(retry).frame(width:proxy.size.width,height:proxy.size.height).background(.gray.opacity(0.12)).clipped()
        }
    }
}
