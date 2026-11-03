package com.example.afghanhound_0_0_1

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.FlutterInjector
import io.flutter.plugin.common.MethodChannel
import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import ai.onnxruntime.TensorInfo
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val _obj_Worker = Executors.newSingleThreadExecutor()
    private var _obj_Session: OrtSession? = null
    private var _obj_Channel: MethodChannel? = null

    override fun configureFlutterEngine(FlutterEngine: FlutterEngine) {
        super.configureFlutterEngine(FlutterEngine)
        _obj_Channel = MethodChannel(FlutterEngine.dartExecutor.binaryMessenger, "afghanhound/sface")
        _obj_Channel!!.setMethodCallHandler { obj_Call, obj_Result ->
            _obj_Worker.execute {
                try {
                    val obj_Value: Any? = when (obj_Call.method) {
                        "Initialize" -> {
                            if (_obj_Session == null) {
                                val str_Path = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset("assets/models/sface.onnx")
                                val arr_Model = assets.open(str_Path).use { it.readBytes() }
                                OrtSession.SessionOptions().use { obj_Options ->
                                    obj_Options.setIntraOpNumThreads(2)
                                    val obj_Session = OrtEnvironment.getEnvironment().createSession(arr_Model, obj_Options)
                                    try {
                                        val obj_Input = obj_Session.inputInfo.values.single().info as TensorInfo
                                        val obj_Output = obj_Session.outputInfo.values.single().info as TensorInfo
                                        check(obj_Input.shape.contentEquals(longArrayOf(1, 3, 112, 112)))
                                        check(obj_Output.shape.contentEquals(longArrayOf(1, 128)))
                                        _obj_Session = obj_Session
                                    } catch (obj_Error: Exception) {
                                        obj_Session.close()
                                        throw obj_Error
                                    }
                                }
                            }
                            null
                        }
                        "GetEmbedding" -> {
                            val obj_Session = checkNotNull(_obj_Session)
                            val arr_Bytes = obj_Call.arguments as ByteArray
                            require(arr_Bytes.size == 3 * 112 * 112 * 4)
                            val obj_Buffer = ByteBuffer.wrap(arr_Bytes).order(ByteOrder.LITTLE_ENDIAN).asFloatBuffer()
                            OnnxTensor.createTensor(OrtEnvironment.getEnvironment(), obj_Buffer, longArrayOf(1, 3, 112, 112)).use { obj_Tensor ->
                                obj_Session.run(mapOf(obj_Session.inputNames.single() to obj_Tensor)).use { obj_Output ->
                                    val arr_Output = (obj_Output[0].value as Array<*>)[0] as FloatArray
                                    require(arr_Output.size == 128 && arr_Output.all { it.isFinite() })
                                    DoubleArray(arr_Output.size) { int_Index -> arr_Output[int_Index].toDouble() }
                                }
                            }
                        }
                        "Close" -> { _obj_Session?.close(); _obj_Session = null; null }
                        else -> throw IllegalArgumentException("Unsupported method")
                    }
                    runOnUiThread { obj_Result.success(obj_Value) }
                } catch (obj_Error: Exception) {
                    runOnUiThread { obj_Result.error("SFACE", "SFace 실행에 실패했습니다: ${obj_Error.javaClass.simpleName}", null) }
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(FlutterEngine: FlutterEngine) {
        _obj_Channel?.setMethodCallHandler(null)
        _obj_Worker.execute { _obj_Session?.close(); _obj_Session = null }
        super.cleanUpFlutterEngine(FlutterEngine)
    }

    override fun onDestroy() {
        super.onDestroy()
        _obj_Worker.shutdown()
    }
}
