// Shared by the customer page and the staff page.

export const esc = (s) =>
  String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

export const fmtDims = (d) => {
  if (!d) return '';
  const cm = (m) => Math.round(m * 100);
  const inch = (m) => Math.round(m * 39.3701);
  return `${cm(d.width)} × ${cm(d.depth)} × ${cm(d.height)} cm (${inch(d.width)} × ${inch(d.depth)} × ${inch(d.height)} in)`;
};

// AR Quick Look links work only in Safari on iPhone/iPad.
export const supportsQuickLook = document.createElement('a').relList.supports?.('ar') ?? false;

const placeholder = `data:image/svg+xml,${encodeURIComponent(
  '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><rect width="100" height="100" fill="#d9dde4"/><text x="50" y="54" font-family="sans-serif" font-size="10" text-anchor="middle" fill="#5f6672">3D model</text></svg>',
)}`;

/**
 * Interactive viewer for one scan.
 * - GLB available: <model-viewer> (drag to spin, pinch to zoom on any device),
 *   with an AR button: Quick Look on iPhone (uses the USDZ if there is one,
 *   otherwise model-viewer converts the GLB), Scene Viewer/WebXR on Android.
 * - USDZ only: picture that opens AR Quick Look on iPhone, or a download elsewhere.
 * AR is locked to true scale so the pallet appears at its real size.
 */
export function scanViewer(s, name) {
  const alt = `3D scan of ${esc(name)}${s.palletId ? ', pallet ' + esc(s.palletId) : ''}`;
  if (s.glbUrl) {
    return `<model-viewer class="viewer" src="${esc(s.glbUrl)}" ${s.modelUrl ? `ios-src="${esc(s.modelUrl)}"` : ''}
        alt="${alt}" ${s.thumbnailUrl ? `poster="${esc(s.thumbnailUrl)}"` : ''}
        camera-controls touch-action="pan-y" auto-rotate auto-rotate-delay="1500" shadow-intensity="1"
        ar ar-modes="webxr scene-viewer quick-look" ar-scale="fixed" ar-placement="floor" loading="lazy">
      <button slot="ar-button" class="ar-btn">View in your space</button>
    </model-viewer>`;
  }
  const img = `<img class="viewer" src="${esc(s.thumbnailUrl ?? placeholder)}" alt="${alt}">`;
  if (supportsQuickLook) {
    // rel="ar" with an <img> as first child = native AR Quick Look (3D + AR modes).
    return `<a class="viewer-link" rel="ar" href="${esc(s.modelUrl)}#allowsContentScaling=0">${img}<span class="ar-btn">View in 3D / AR</span></a>`;
  }
  return `<a class="viewer-link" href="${esc(s.modelUrl)}" download>${img}<span class="ar-btn">Open on an iPhone to view in 3D</span></a>`;
}
