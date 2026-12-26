$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force android/src/main/assets,example/assets,build | Out-Null
function Get-VerifiedAsset($url,$file,$hash) {
    if (!(Test-Path $file) -or (Get-FileHash $file).Hash -ne $hash) {
        curl.exe -fLsS --retry 3 $url -o "$file.part"
        if ($LASTEXITCODE -ne 0 -or (Get-FileHash "$file.part").Hash -ne $hash) { throw "Invalid asset $file" }
        Move-Item "$file.part" $file -Force
    }
}
Get-VerifiedAsset 'https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_lite/float16/1/pose_landmarker_lite.task' 'android/src/main/assets/pose_landmarker_lite.task' '59929E1D1EE95287735DDD833B19CF4AC46D29BC7AFDDBBF6753C459690D574A'
Get-VerifiedAsset 'https://raw.githubusercontent.com/scikit-image/scikit-image/v0.24.0/skimage/data/astronaut.png' 'build/astronaut.png' '88431CD9653CCD539741B555FB0A46B61558B301D4110412B5BC28B5E3EA6CB5'
$photo = [Drawing.Image]::FromFile("$PSScriptRoot/build/astronaut.png")
try {
    $offset = @(0,170,288)
    foreach ($i in 0..3) {
        $canvas = [Drawing.Bitmap]::new(800,512)
        $g = [Drawing.Graphics]::FromImage($canvas)
        try {
            $g.Clear([Drawing.Color]::FromArgb(38,49,54))
            if ($i -lt 3) { $g.DrawImage($photo,$offset[$i],0,512,512) }
            $canvas.Save("$PSScriptRoot/example/assets/$i.png",[Drawing.Imaging.ImageFormat]::Png)
        } finally { $g.Dispose(); $canvas.Dispose() }
    }
} finally { $photo.Dispose() }
# NASA S63-01755, public domain
Get-VerifiedAsset 'https://upload.wikimedia.org/wikipedia/commons/8/8f/Gordon_Cooper_posing_in_suit.jpg' 'build/full.jpg' '945BB4FA5B4F0B9C2CE910190BB68B19BB3DFFF695A753F65884CAD8C6B7491F'
$full=[Drawing.Image]::FromFile("$PSScriptRoot/build/full.jpg")
$face=[Drawing.Image]::FromFile("$PSScriptRoot/build/astronaut.png")
try {
    foreach($i in 4..11){
        $canvas=[Drawing.Bitmap]::new(640,640)
        $g=[Drawing.Graphics]::FromImage($canvas)
        try {
            $g.Clear([Drawing.Color]::Gray)
            switch($i){
                4 { $g.DrawImage($full,84,0,472,640) }
                5 { $g.DrawImage($full,210,168,220,300) }
                6 { $g.DrawImage($face,-130,-75,1024,1024) }
                7 { $g.DrawImage($face,64,128,512,512) }
                default {
                    $g.DrawImage($face,0,0,640,640)
                    if($i -eq 9){
                        $g.Clear([Drawing.Color]::White)
                        $g.DrawImage($face,140,160,400,400)
                    }
                    $shade=switch($i){
                        8 { [Drawing.Color]::FromArgb(185,0,0,0) }
                        9 { [Drawing.Color]::FromArgb(160,0,0,0) }
                        10 { [Drawing.Color]::FromArgb(220,255,255,255) }
                        11 { [Drawing.Color]::FromArgb(165,0,0,0) }
                    }
                    $brush=[Drawing.SolidBrush]::new($shade)
                    if($i -eq 9){$g.FillRectangle($brush,140,160,400,400)}
                    elseif($i -eq 11){$g.FillEllipse($brush,132,0,300,269)}
                    else{$g.FillRectangle($brush,0,0,640,640)}
                    $brush.Dispose()
                }
            }
            $canvas.Save("$PSScriptRoot/example/assets/$i.png",[Drawing.Imaging.ImageFormat]::Png)
        } finally { $g.Dispose(); $canvas.Dispose() }
    }
} finally { $full.Dispose(); $face.Dispose() }
