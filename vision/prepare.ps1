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
