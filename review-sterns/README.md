# Fleet review for 0.6.4 playtest 3

The 14 player and traffic inspection images come from the game pack in the [release build](https://github.com/leo42066/port-royal-atlantic/actions/runs/47657049460). The two ketch views below come from the same source revision running locally in the game world.

![Ketch at sea](ketch-at-sea.jpg)
![View from the helm](ketch-from-helm.jpg)

## Checks

The hull check compared existing components, transforms, visibility, meshes and surface materials before and after fitting the ensign, with the masthead cloth allowed to share the regional flag. All 182 combinations of player or traffic hulls and shipyards passed. The test also checks that the old lettering shader and masks are absent from the pack.

The large ships retain their individual vessel names, including Providence, De Zwaan, Santa Lucía and Kestrel. Regional names remain in the yard and career records. The ketch save test created a Boston-built ship using the previous candidate, then loaded it with the new source. Its hull, builder, flag, chart position and clock were preserved. The paint was absent on load.
