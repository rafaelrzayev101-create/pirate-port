# The sheet's colours on the snapshot

`python3 tools/build/palette.py k1` (stage 4 plan, L2; owner's answer 32): 3 runs of the palette's three cameras (tools/build/cameras.json, "palette") in Play, the live look equal to Style.luau. Each lit colour within 10% of the sheet in every channel, shadows colder than the sun.

## k1-1

| Check | Detail | OK |
| --- | --- | --- |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-k1-1-harbour.jpg | info |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-k1-1-plot.jpg | info |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-k1-1-water.jpg | info |
| sand in sun | #E0D8A7 against #F0D9A0 (-7/+0/+4%; -16/-1/+7 of 255), 1481 nodes | PASS |
| grass in sun | #81B65A against #7DB855 (+3/-1/+6%; +4/-2/+5 of 255), 1624 nodes | PASS |
| plank in sun | #D4AA69 against #D9A066 (-2/+6/+3%; -5/+10/+3 of 255), 3241 nodes | PASS |
| roof in sun | #C76A3E against #C8643C (+0/+6/+3%; -1/+6/+2 of 255), 337 nodes | PASS |
| water in sun | #2DB7AD against #2FB5B0 (-4/+1/-2%; -2/+2/-3 of 255), 37513 nodes | PASS |
| ground in sun | #7EA55C against #7DB855 (+1/-10/+8%; +1/-19/+7 of 255), 83 nodes | info |
| sand: shadow | too few nodes (1481 in sun, 8 in shadow) | info |
| grass: shadow | too few nodes (1624 in sun, 1 in shadow) | info |
| plank: the shadow is colder | shadow #232023, sun #D4AA69: blue/red 2.02 times the sun's (need 1.15) | PASS |

## k1-2

| Check | Detail | OK |
| --- | --- | --- |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-k1-2-harbour.jpg | info |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-k1-2-plot.jpg | info |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-k1-2-water.jpg | info |
| sand in sun | #E0D8A7 against #F0D9A0 (-7/+0/+4%; -16/-1/+7 of 255), 1481 nodes | PASS |
| grass in sun | #81B65A against #7DB855 (+3/-1/+6%; +4/-2/+5 of 255), 1624 nodes | PASS |
| plank in sun | #D4AA69 against #D9A066 (-2/+6/+3%; -5/+10/+3 of 255), 3241 nodes | PASS |
| roof in sun | #C7693E against #C8643C (+0/+5/+3%; -1/+5/+2 of 255), 337 nodes | PASS |
| water in sun | #2DB8AD against #2FB5B0 (-4/+2/-2%; -2/+3/-3 of 255), 37513 nodes | PASS |
| ground in sun | #7EA55C against #7DB855 (+1/-10/+8%; +1/-19/+7 of 255), 83 nodes | info |
| sand: shadow | too few nodes (1481 in sun, 8 in shadow) | info |
| grass: shadow | too few nodes (1624 in sun, 1 in shadow) | info |
| plank: the shadow is colder | shadow #232023, sun #D4AA69: blue/red 2.02 times the sun's (need 1.15) | PASS |

## k1-3

| Check | Detail | OK |
| --- | --- | --- |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-k1-3-harbour.jpg | info |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-k1-3-plot.jpg | info |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-k1-3-water.jpg | info |
| sand in sun | #DED6A6 against #F0D9A0 (-8/-1/+4%; -18/-3/+6 of 255), 1481 nodes | PASS |
| grass in sun | #86BD5A against #7DB855 (+7/+3/+6%; +9/+5/+5 of 255), 1624 nodes | PASS |
| plank in sun | #D4AA69 against #D9A066 (-2/+6/+3%; -5/+10/+3 of 255), 3241 nodes | PASS |
| roof in sun | #C66A3F against #C8643C (-1/+6/+5%; -2/+6/+3 of 255), 337 nodes | PASS |
| water in sun | #2CB7AD against #2FB5B0 (-6/+1/-2%; -3/+2/-3 of 255), 37513 nodes | PASS |
| ground in sun | #7CA35B against #7DB855 (-1/-11/+7%; -1/-21/+6 of 255), 83 nodes | info |
| sand: shadow | too few nodes (1481 in sun, 8 in shadow) | info |
| grass: shadow | too few nodes (1624 in sun, 1 in shadow) | info |
| plank: the shadow is colder | shadow #232023, sun #D4AA69: blue/red 2.02 times the sun's (need 1.15) | PASS |

Result: PASS

## The numbers it passed with (Style.luau; tests/style.spec.luau checks them)

- `light.sunElevationMin` = 25
- `light.sunElevationMax` = 35
- `light.clockTime` = 8.2
- `light.geographicLatitude` = 0
- `light.sunColor` = #FFF1D6
- `light.ambient` = #16182A
- `light.outdoorAmbient` = #2A2D44
- `light.shadowColor` = #484D7A
- `light.environmentDiffuseScale` = 0.25
- `light.environmentSpecularScale` = 0.6
- `light.brightness` = 5
- `light.exposureCompensation` = 0.15
- `sky.hazeDensity` = 0.1
- `sky.hazeOffset` = 0.25
- `sky.haze` = 0.8
- `sky.hazeGlare` = 0.15
- `sky.hazeColor` = #E6E2D8
- `sky.hazeDecay` = #B8C2CC
- `sky.cloudCover` = 0.55
- `sky.cloudDensity` = 0.55
- `sky.cloudColor` = #FFFFFF
- `sky.sunAngularSize` = 11
- `water.waterColor` = #2FB5B0
- `water.waterTransparency` = 0
- `water.waterReflectance` = 0.05
- `water.waterWaveSize` = 0.12
- `water.waterWaveSpeed` = 8
- `water.foamColor` = #FFFFFF
- `water.foamTransparencyMin` = 0.3
- `water.foamTransparencyMax` = 0.6
- `water.foamPeriod` = 4
- `water.foamOuterFade` = 0.2
- `palette.roof` = #C8643C
- `palette.darkWood` = #6B4530
- `palette.plank` = #D9A066
- `palette.stone` = #E8DCC4
- `palette.sand` = #F0D9A0
- `palette.grass` = #7DB855
- `palette.ground` = #7DB855
- `palette.rock` = #B3AA9C
- `palette.mountain` = #8C96A3
- `accents.iron` = #3A3A40
- `accents.belt` = #2D2D32
- `accents.roller` = #6E6E73
- `accents.ember` = #E66E28
- `accents.awning` = #285A96
- `accents.stripe` = #F0C428
- `accents.stripeDark` = #282828
- `accents.signText` = #FFECBE
- `accents.gateText` = #FFDC5A
- `calibration.engineWater` = #1E676A
- `calibration.engineSand` = #FFF5A8
- `calibration.engineGrass` = #6FB95A
