// WaterAC by AmirALiZzZ (github.com/AmirALiZzZ) | based on FIREAC (c) Amirreza Jaberi | AGPL-3.0
const resource = window.GetParentResourceName ? window.GetParentResourceName() : 'WaterAC'
export const nui = (name, data = {}) =>
  fetch(`https://${resource}/${name}`, { method: 'POST', body: JSON.stringify(data) }).catch(() => {})
