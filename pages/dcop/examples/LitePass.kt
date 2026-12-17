import org.tensorflow.lite.DataType
import org.tensorflow.lite.Interpreter
import java.nio.ByteBuffer
import java.nio.ByteOrder

// Compile with the LiteRT Android dependency and WindowMap.kt.
fun runPass(engine: Interpreter, argb: IntArray, w: Int, h: Int): FloatArray {
    val input = engine.getInputTensor(0)
    val output = engine.getOutputTensor(0)
    require(input.dataType() == DataType.FLOAT32)
    require(output.dataType() == DataType.FLOAT32)
    require(input.shape().contentEquals(intArrayOf(1, 3, h, w)))
    val dims = output.shape()
    require(dims.size == 3 && dims[0] == 1 && dims[2] == 6)

    val bytes = ByteBuffer.allocateDirect(output.numBytes())
        .order(ByteOrder.nativeOrder())
    engine.run(packNchw(argb, w, h), bytes)
    bytes.rewind()
    val rows = FloatArray(dims[1] * dims[2])
    bytes.asFloatBuffer().get(rows)
    return rows
}
