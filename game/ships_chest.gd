extends Control
var game
func setup(owner_game):
	game=owner_game
	game.ui.root.add_child(self)
	hide()
func open(box:Dictionary):
	game.page="chest"
	game.ui.hud.hide()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	game.inventory_from_desk=false
	game.inventory.aboard=not game.ashore
	game.inventory.open(game.econ,box)
