{{flutter_js}}
{{flutter_build_config}}

// Draw straight into the page's canvas. CanvasKit's default draws off-screen
// and copies every frame into the page (createImageBitmap), which was ~40% of
// the CPU time while booping on phones. That copy only helps apps that mix
// HTML views into the canvas; Quippets has none.
_flutter.loader.load({
  config: { canvasKitForceMultiSurfaceRasterizer: true },
});
