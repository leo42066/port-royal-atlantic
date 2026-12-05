# Waterfront layout review

The landing and lane studies define the sightlines for twelve districts. The review combines the street plans and camera transforms in Waterfront-Studies-Source.zip with the catalog and furnished scenes in Astra-Buildings-by-City.zip. Waterfront-Studies-4K.zip supplies the comparison views. The three archives are the artist's inputs. See Review.txt for controls and measured routes.

## Building the review

Use Python 3.10 or newer with Pillow and Godot 4.7.2. From this folder run the following commands with the paths to the three archives and a fresh output directory.

```sh
python prepare.py Waterfront-Studies-Source.zip Astra-Buildings-by-City.zip Waterfront-Studies-4K.zip /tmp/districts
godot --headless --editor --path /tmp/districts/project --import
godot --path /tmp/districts/project
godot --headless --editor --path /tmp/districts/project --export-pack Windows /tmp/districts/Waterfront.pck
godot --headless --main-pack /tmp/districts/Waterfront.pck --fixed-fps 60 --script res://check.gd
godot --headless --main-pack /tmp/districts/Waterfront.pck --script res://capture.gd
```

Use the Windows x64 release template of the same engine version as Waterfront.exe alongside the pack. Include the licenses and Review.txt. With a display and CAPTURE set to an existing output directory, capture.gd saves the live views for Port Royal and Boston. Without CAPTURE it checks the reference toggle at both viewpoints in all districts.

## Using the layouts in the sailing game

placements.json contains the buildings, scales, street graph and both cameras in metres, relative to the shore end of the study pier. The coordinates use the harbor's axes. Positive X points toward water. Y is elevation. Yaw is in radians about Y. The data retains the source terrain heights as offsets for planning. Camera records contain eye, target and horizontal field of view in degrees. Every building identifies an asset in the city catalog. S is the outer end of the pier and g is its shore end. W, P, F and Y identify the warehouse, provisions, freight office and shipyard approaches.

The review operates separately from voyage.tscn. Its layout data is a reference for fitting districts to the live shore and has no effect on saves or existing docks. Refit elevations and foundations to the live terrain. Rotate the service markers and collision shapes with their buildings. Check the actual gangplank, loaded walks, existing save positions, sightlines and frame time in the sailing game before shipping a district. Port Royal merits a freight berth near Lime Quay Stores. Boston needs space along the pier for the planned hauling lines. Neither change is present in the review.

The source districts provide the architecture, planting, paths and camera compositions. The review adds matched live and reference views, kit scene bindings, maps, measurements and the harbor-relative placement data. The daylight material is shared across exterior buildings, with the supplied sky shader bound to the sky.
