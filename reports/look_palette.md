# The sheet's colours on the snapshot

`python3 tools/build/palette.py l2` (stage 4 plan, L2; owner's answer 32): 3 runs of the three cameras of tools/build/cameras.json in Play, the live look equal to Style.luau. Each lit colour within 10% of the sheet in every channel, shadows colder than the sun.

## l2-1

| Check | Detail | OK |
| --- | --- | --- |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-l2-1-harbour.jpg | info |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-l2-1-plot.jpg | info |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-l2-1-water.jpg | info |
| sand in sun | #D8CE9C against #F0D9A0 (-10/-5/-2%; -24/-11/-4 of 255), 1481 nodes | PASS |
| grass in sun | #80B558 against #7DB855 (+2/-2/+4%; +3/-3/+3 of 255), 1107 nodes | PASS |
| plank in sun | #D4AA67 against #D9A066 (-2/+6/+1%; -5/+10/+1 of 255), 3241 nodes | PASS |
| roof in sun | #C5673C against #C8643C (-2/+3/+0%; -3/+3/+0 of 255), 337 nodes | PASS |
| water in sun | #2CB7AD against #2FB5B0 (-6/+1/-2%; -3/+2/-3 of 255), 37513 nodes | PASS |
| ground in sun | #79A357 against #7DB855 (-3/-11/+2%; -4/-21/+2 of 255), 83 nodes | info |
| sand: shadow | too few nodes (1481 in sun, 8 in shadow) | info |
| grass: shadow | too few nodes (1107 in sun, 1 in shadow) | info |
| plank: the shadow is colder | shadow #232022, sun #D4AA67: blue/red 2.00 times the sun's (need 1.15) | PASS |

## l2-2

| Check | Detail | OK |
| --- | --- | --- |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-l2-2-harbour.jpg | info |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-l2-2-plot.jpg | info |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-l2-2-water.jpg | info |
| sand in sun | #D8CF9D against #F0D9A0 (-10/-5/-2%; -24/-10/-3 of 255), 1481 nodes | PASS |
| grass in sun | #82B75A against #7DB855 (+4/-1/+6%; +5/-1/+5 of 255), 1107 nodes | PASS |
| plank in sun | #D4AA69 against #D9A066 (-2/+6/+3%; -5/+10/+3 of 255), 3241 nodes | PASS |
| roof in sun | #C66A3E against #C8643C (-1/+6/+3%; -2/+6/+2 of 255), 337 nodes | PASS |
| water in sun | #2DB8AD against #2FB5B0 (-4/+2/-2%; -2/+3/-3 of 255), 37513 nodes | PASS |
| ground in sun | #7EA55C against #7DB855 (+1/-10/+8%; +1/-19/+7 of 255), 83 nodes | info |
| sand: shadow | too few nodes (1481 in sun, 8 in shadow) | info |
| grass: shadow | too few nodes (1107 in sun, 1 in shadow) | info |
| plank: the shadow is colder | shadow #232023, sun #D4AA69: blue/red 2.02 times the sun's (need 1.15) | PASS |

## l2-3

| Check | Detail | OK |
| --- | --- | --- |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-l2-3-harbour.jpg | info |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-l2-3-plot.jpg | info |
| capture | /home/gustav-may1943/pirate-port/play-shots/build-l2-3-water.jpg | info |
| sand in sun | #D8CF9D against #F0D9A0 (-10/-5/-2%; -24/-10/-3 of 255), 1481 nodes | PASS |
| grass in sun | #82B75B against #7DB855 (+4/-1/+7%; +5/-1/+6 of 255), 1107 nodes | PASS |
| plank in sun | #D4AA69 against #D9A066 (-2/+6/+3%; -5/+10/+3 of 255), 3241 nodes | PASS |
| roof in sun | #C66A3E against #C8643C (-1/+6/+3%; -2/+6/+2 of 255), 337 nodes | PASS |
| water in sun | #2DB8AD against #2FB5B0 (-4/+2/-2%; -2/+3/-3 of 255), 37513 nodes | PASS |
| ground in sun | #7EA55C against #7DB855 (+1/-10/+8%; +1/-19/+7 of 255), 83 nodes | info |
| sand: shadow | too few nodes (1481 in sun, 8 in shadow) | info |
| grass: shadow | too few nodes (1107 in sun, 1 in shadow) | info |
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
