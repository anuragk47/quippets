{{flutter_js}}
{{flutter_build_config}}

// Draw straight into the page's canvas. The default CanvasKit path draws
// off-screen and copies every frame into the page (createImageBitmap),
// which was ~40% of the CPU time while booping on phones. That copy only
// helps apps with HTML views mixed into the canvas; Quippets has none.
// ?rz=offscreen brings the default back for comparison.
(function () {
  var rz = new URLSearchParams(location.search).get('rz');
  _flutter.loader.load({
    config: { canvasKitForceMultiSurfaceRasterizer: rz !== 'offscreen' },
  });
})();
