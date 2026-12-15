extends "res://architecture.gd"
# The palette is specified in sRGB. Forward+ expects linear vertex colours,
# unlike the compatibility renderer. Convert per face at build time so signs,
# timber, dark window frames and the stone retain their relative contrast.
var linear_palette=RenderingServer.get_current_rendering_method()!="gl_compatibility"

func face(a,b,c,d,tint,material=0):
	super(a,b,c,d,tint.srgb_to_linear() if linear_palette else tint,material)
