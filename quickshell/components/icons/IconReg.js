.pragma library
// Test-only registry (MODEX_TEST=1): icons and labels register here, ModexIpc.alignCheck() walks it.
var icons = [];
var labels = [];
var unknown = {};
function addIcon(i) { icons.push(i); }
function delIcon(i) { var k = icons.indexOf(i); if (k >= 0) icons.splice(k, 1); }
function addLabel(l) { labels.push(l); }
function delLabel(l) { var k = labels.indexOf(l); if (k >= 0) labels.splice(k, 1); }
function markUnknown(n) { unknown[n] = (unknown[n] || 0) + 1; }
