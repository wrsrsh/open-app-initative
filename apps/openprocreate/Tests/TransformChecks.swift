import Foundation

enum TransformChecks {
    static func run() {
        func equal(_ a:CGPoint,_ b:CGPoint) { precondition(hypot(a.x-b.x,a.y-b.y) < 0.0001) }
        let box = CGRect(x:84,y:230,width:310,height:180)
        var operations = 0
        for horizontal in [true,false] {
            for vertical in [true,false] {
                for angle in stride(from:-180,through:180,by:4) {
                    let pose = LayerPose(translation:CGSize(width:7,height:24),scale:1.28,angle:Double(angle),
                                         flipX:horizontal,flipY:vertical)
                    for zoom:CGFloat in [0.15,1,4,21] {
                        let frame = TransformFrame(area:box,pose:pose,displayScale:zoom)
                        let corners = frame.corners
                        let top = frame.top
                        let turn = frame.rotationHandle
                        precondition(abs(hypot(turn.x-top.x,turn.y-top.y)*zoom-33) < 0.0001)
                        precondition(frame.grip(at:turn) == .turn)
                        let center = frame.center
                        let end = CGPoint(x:center.x-(turn.y-center.y),y:center.y+(turn.x-center.x))
                        let rotated = frame.dragged(.turn,from:turn,to:end)
                        let rotatedFrame = TransformFrame(area:box,pose:rotated,displayScale:zoom)
                        equal(rotatedFrame.rotationHandle,end)
                        equal(rotatedFrame.center,center)
                        let moved = frame.dragged(.move,from:top,to:CGPoint(x:top.x+10,y:top.y-52))
                        equal(TransformFrame(area:box,pose:moved,displayScale:zoom).center,
                              CGPoint(x:center.x+10,y:center.y-52))
                        for (i,corner) in corners.enumerated() {
                            let grip = frame.grip(at:corner)
                            precondition(grip == .corner(i))
                            let opposite = (i+2)%4
                            let fixed = corners[opposite]
                            for ratio:CGFloat in [0.001,0.32,1.0,1.25,8.0] {
                                let goal = CGPoint(x:fixed.x + ratio*(corner.x-fixed.x),y:fixed.y + ratio*(corner.y-fixed.y))
                                let result = frame.dragged(grip,from:corner,to:goal)
                                let changed = TransformFrame(area:box,pose:result,displayScale:zoom)
                                equal(changed.corners[opposite],fixed)
                                precondition((0.05...3).contains(result.scale))
                                if ratio >= 0.32 && ratio <= 1.25 { equal(changed.corners[i],goal) }
                                operations += 1
                            }
                        }
                    }
                }
            }
        }
        print("Checked \(operations) corner resizes, pivots, mirrors, angular wrap and constant handle reach")
    }
}
