shader_type spatial;
render_mode cull_disabled,depth_prepass_alpha;
#define FOLIAGE
#define ASPLENIUM
// The scan packs 16 tightly spaced blades. This cutoff keeps their
// narrow borders stable as the sampler switches to the coarser mips.
const float FERN_CUT = .34;
#include "tissue.gdshaderinc"
uniform sampler2D vein : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D vein_normal : hint_normal, repeat_disable, filter_linear_mipmap_anisotropic;
#include "botany.gdshaderinc"
