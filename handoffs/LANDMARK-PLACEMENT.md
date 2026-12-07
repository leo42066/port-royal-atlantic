# Landmark integration

The game projects the geographic anchors in `game/world/landmarks.json` into its sailing chart. Completed models belong in `game/art/landmarks/<id>.tscn`. The scene root is a Node3D. Use metres, +Y up and local −Z pointing along the listed bearing. Bridge origins are on the underside of the navigable span. A shore model's origin rests at the sampled terrain height. The reported navigational clearances are reference heights at the channel, subject to the finished model's physical measurement.

Author piers and decks as StaticBody3D shapes. Keep the channel between piers clear. The host registers those shapes when the asset enters range and checks hull and mast clearance. Missing assets have no collision. Dry-land assets with submerged anchors stay unloaded pending shoreline integration. Geirangerfjord and Nærøyfjord are terrain reference points. They currently use the world terrain.

The original coordinates distinguish the two East River bridges and all four Giza sites. At this compressed scale their final art must be fitted together and judged from a boat. No final landmark meshes were in this delivery.

Source references for geographic and navigation control points include the St. Lawrence Seaway Handbook and its water-level tables, the USACE Navigation Data Center Lock Performance Monitoring System feature layer, US Coast Guard bridge clearance charts, the Golden Gate Bridge District, and UNESCO World Heritage property maps.
