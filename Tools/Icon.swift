import AppKit

let bmp=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:1024,pixelsHigh:1024,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
let ctx=NSGraphicsContext(bitmapImageRep:bmp)!
NSGraphicsContext.current=ctx
let black=NSColor(red:0.095,green:0.105,blue:0.094,alpha:1)
let beige=NSColor(red:1,green:0.956,blue:0.827,alpha:1)
let yellow=NSColor(red:1,green:0.75,blue:0.11,alpha:1)
let orange=NSColor(red:0.97,green:0.28,blue:0.105,alpha:1)
func box(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ r:CGFloat,_ c:NSColor) {
    c.setFill()
    NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:r,yRadius:r).fill()
}
box(0,0,1024,1024,0,black)
let t=NSAffineTransform()
t.translateX(by:512,yBy:512)
t.rotate(byDegrees:-10)
t.translateX(by:-512,yBy:-512)
t.concat()
box(489,272,340,458,32,beige)
box(498,309,304,383,12,black)
for x in stride(from:650,to:805,by:57){box(x,625,32,42,5,beige);box(x,337,32,42,5,beige)}
box(580,403,195,199,10,orange)
box(320,795,190,74,16,beige)
box(209,755,406,53,15,beige)
box(209,183,406,53,15,beige)
box(224,254,376,482,8,yellow)
box(224,307,376,57,0,orange)
box(224,385,376,17,0,black)
let font = NSFont.systemFont(ofSize:190,weight:.black)
("35" as NSString).draw(at:NSPoint(x:280,y:421),withAttributes:[.font:font,.foregroundColor:black,.obliqueness:0.09])
NSGraphicsContext.current?.flushGraphics()
try bmp.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"FilmShelf/Assets.xcassets/AppIcon.appiconset/icon.png"))
