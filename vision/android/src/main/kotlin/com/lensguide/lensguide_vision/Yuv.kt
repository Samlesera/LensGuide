package com.lensguide.lensguide_vision

import android.graphics.Bitmap
import kotlin.math.roundToInt

// Inverse sample the upright preview, avoiding full-size intermediate bitmaps.
internal class Yuv(val f: CameraFrame) {
    private val w=f.width.toInt()
    private val h=f.height.toInt()
    private val swap=f.rotation==90L || f.rotation==270L
    private val rw=if(swap) h else w
    private val rh=if(swap) w else h
    private val cw=(f.right-f.left)*rw
    private val ch=(f.bottom-f.top)*rh
    private val scale=minOf(1.0,640.0/maxOf(cw,ch))
    val width=(cw*scale).roundToInt()
    val height=(ch*scale).roundToInt()

    init {
        require(f.width in 2L..8192L && f.height in 2L..8192L && f.timestampMs in 0L..Long.MAX_VALUE/1000)
        require(f.rotation in listOf(0L,90L,180L,270L) && f.planes.size==3)
        require(f.left>=0 && f.top>=0 && f.right<=1 && f.bottom<=1 && width>0 && height>0)
        f.planes.forEachIndexed { i,p ->
            val cols=if(i==0) w else (w+1)/2
            val rows=if(i==0) h else (h+1)/2
            require(p.rowStride in 1L..1048576L && p.pixelStride in 1L..16L)
            val end=(cols-1)*p.pixelStride+1
            require(end<=p.rowStride && (rows-1)*p.rowStride+end<=p.bytes.size)
        }
    }

    fun source(x:Int,y:Int):Int {
        val u=(rw*f.left+(x+.5)*cw/width).toInt().coerceIn(0,rw-1)
        val v=(rh*f.top+(y+.5)*ch/height).toInt().coerceIn(0,rh-1)
        return when(f.rotation){
            90L -> (h-1-u)*w+v
            180L -> (h-1-v)*w+w-1-u
            270L -> u*w+w-1-v
            else -> v*w+u
        }
    }

    private fun YuvPlane.at(x:Int,y:Int)=bytes[y*rowStride.toInt()+x*pixelStride.toInt()].toInt() and 255
    private fun channel(n:Int)=((n+128) shr 8).coerceIn(0,255)
    fun color(i:Int):Int {
        val x=i%w
        val y=i/w
        val l=298*(f.planes[0].at(x,y)-16)
        val u=f.planes[1].at(x/2,y/2)-128
        val v=f.planes[2].at(x/2,y/2)-128
        return (255 shl 24) or (channel(l+409*v) shl 16) or
            (channel(l-100*u-208*v) shl 8) or channel(l+516*u)
    }
    fun bitmap():Bitmap {
        val rgb=IntArray(width*height){color(source(it%width,it/width))}
        return Bitmap.createBitmap(rgb,width,height,Bitmap.Config.ARGB_8888)
    }
}
