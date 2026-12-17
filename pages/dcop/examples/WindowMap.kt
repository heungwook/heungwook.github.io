import java.nio.ByteBuffer
import java.nio.ByteOrder

fun packNchw(argb: IntArray, width: Int, height: Int): ByteBuffer {
    require(width > 0 && height > 0)
    require(width.toLong() * height == argb.size.toLong())
    val n = argb.size
    val bytes = ByteBuffer.allocateDirect(Math.multiplyExact(n, 12))
        .order(ByteOrder.nativeOrder())
    val rgb = bytes.asFloatBuffer()
    argb.forEachIndexed { p, color ->
        rgb.put(p,         ((color ushr 16) and 255) / 255f)
        rgb.put(n + p,     ((color ushr 8) and 255) / 255f)
        rgb.put(2 * n + p, (color and 255) / 255f)
    }
    return bytes
}
// ---
data class Point(val x: Double, val y: Double)
data class Crop(val x: Int, val y: Int, val side: Int) {
    init { require(side > 0) }

    fun toFrame(p: Point, inputSide: Int): Point {
        require(inputSide > 0)
        val scale = side.toDouble() / inputSide
        return Point(x + p.x * scale, y + p.y * scale)
    }

    // The sensor image is rotated 90 degrees clockwise for display.
    fun sensorOrigin(sensorHeight: Int) =
        Point(y.toDouble(), (sensorHeight - x - side).toDouble())
}
// ---
fun main() {
    val pair = intArrayOf(0xffff0000.toInt(), 0xff00ff00.toInt())
    val packed = packNchw(pair, 2, 1).asFloatBuffer()
    val values = FloatArray(6)
    packed.get(values)
    check(values.contentEquals(floatArrayOf(1f, 0f, 0f, 1f, 0f, 0f)))

    val first = Crop(400, 120, 400)
    val next = Crop(500, 120, 400)
    val a = first.toFrame(Point(75.0, 120.0), 200)
    val b = next.toFrame(Point(25.0, 120.0), 200)
    check(first.sensorOrigin(1280) == Point(120.0, 480.0))
    check(a == b && a == Point(550.0, 360.0))
    println("center = " + a)
}
