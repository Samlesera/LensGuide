package com.lensguide.lensguide_vision
import kotlin.test.*

class YuvTest {
    private val y=YuvPlane(ByteArray(12){if(it==9) 235.toByte() else 16},6,1)
    private val uv=YuvPlane(byteArrayOf(-128,0,-128),4,2)
    private fun frame(r:Long=0,left:Double=0.0)=CameraFrame(4,2,r,1,listOf(y,uv,uv),left,0.0,1.0,1.0)
    @Test fun orientationAndCrop(){
        assertEquals(listOf(0,4,7,3),listOf(0L,90L,180L,270L).map{Yuv(frame(it)).source(0,0)})
        val crop=Yuv(frame(90,.5))
        assertEquals(1,crop.width)
        assertEquals(4,crop.height)
        assertEquals(3,crop.source(0,3))
        assertEquals(2,Yuv(frame(0,.5)).source(0,0))
    }
    @Test fun paddedRowsAndChroma(){
        assertEquals(-1,Yuv(frame()).color(7))
        assertEquals(0xff000000.toInt(),Yuv(frame()).color(0))
        assertFailsWith<IllegalArgumentException>{Yuv(frame(45))}
        assertFailsWith<IllegalArgumentException>{Yuv(frame(0,1.0))}
    }
}
