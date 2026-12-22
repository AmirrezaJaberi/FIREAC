// WaterAC by AmirALiZzZ (github.com/AmirALiZzZ) | based on FIREAC (c) Amirreza Jaberi | AGPL-3.0
import React, { useEffect, useRef, useState } from 'react'
import { createRoot } from 'react-dom/client'
import { createApp } from 'vue'
import Protections from './Protections.vue'
import { nui } from './nui'
import './style.css'

const records = {
  Bans: ['getBanListData', 'updateBanList', 'banList', 'unbanSelectedPlayer', r => ({ banID: +r.BANID }), 'Unban'],
  Admins: ['getAdminListData', 'updateAdminData', 'adminList', 'removeSelectedAdmin', r => ({ id: +r.id }), 'Remove'],
  Whitelist: ['getWhitelistData', 'updateWhiteList', 'whiteList', 'removeWhitelistUser', r => ({ id: +r.id }), 'Remove'],
  'Unban access': ['getUnbanAccessData', 'updateUnbanAccess', 'unbanList', 'removeUnbanAccess', r => ({ id: +r.id }), 'Remove'],
}
const actions = {
  Self: [['godmode', 'Toggle godmode'], ['invisible', 'Toggle invisibility'], ['heal', 'Heal'], ['night', 'Night vision'], ['thermal', 'Thermal vision'], ['giveAllWeapon', 'Give all weapons'], ['removeAllWeapon', 'Remove weapons'], ['suicide', 'Kill my character']],
  Vehicle: [['repairVehicle', 'Repair'], ['cleanVehicle', 'Clean'], ['maxVehicleMods', 'Max upgrades'], ['deleteCurrentVehicle', 'Delete current']],
  Server: [['delete_vehicles', 'Delete all vehicles'], ['delete_peds', 'Delete all peds'], ['delete_objects', 'Delete all objects'], ['delete_all_entity', 'Delete everything']],
}
const tabs = ['Dashboard', 'Players', 'Protections', 'Self', 'Vehicle', 'Teleport', 'Server', ...Object.keys(records)]

function useMessage(handler) {
  useEffect(() => {
    const on = e => handler(e.data || {})
    window.addEventListener('message', on)
    return () => window.removeEventListener('message', on)
  })
}
function Act({ name, data, children, danger, after }) {
  const [armed, setArmed] = useState(false)
  return <button className={danger ? 'danger' : ''} onBlur={() => setArmed(false)} onClick={() => {
    if (danger && !armed) return setArmed(true)
    setArmed(false)
    nui(name, data)
    if (after) setTimeout(after, 400)
  }}>{armed ? 'Click again to confirm' : children}</button>
}
function Dashboard() {
  const [stats, setStats] = useState({})
  useMessage(m => m.action === 'updateDashboardStats' && setStats(m.stats))
  useEffect(() => { nui('getDashboardStats') }, [])
  return <div className="grid">{Object.entries(stats).filter(([, v]) => typeof v !== 'object').map(([k, v]) =>
    <div className="stat" key={k}><b>{String(v)}</b><span>{k}</span></div>)}</div>
}
function Players() {
  const [list, setList] = useState([])
  const [picked, setPicked] = useState(null)
  const [query, setQuery] = useState('')
  const [reason, setReason] = useState('')
  useMessage(m => m.action === 'updatePlayerList' && setList(m.playerList || []))
  useEffect(() => { nui('getAllPlayersData') }, [])
  const data = picked && { playerId: +picked.id, reason: reason || undefined }
  return <div className="split">
    <div>
      <div className="bar"><input placeholder="Search name or ID" value={query} onChange={e => setQuery(e.target.value)} /><Act name="getAllPlayersData">Refresh</Act></div>
      {list.filter(p => `${p.id} ${p.name}`.toLowerCase().includes(query.toLowerCase())).map(p =>
        <button key={p.id} className={'row' + (picked?.id === p.id ? ' on' : '')} onClick={() => setPicked(p)}><span>{p.name}</span><b>{p.id}</b></button>)}
    </div>
    {picked ? <div>
      <h2>{picked.name}</h2>
      <input placeholder="Reason for kick or ban" value={reason} onChange={e => setReason(e.target.value)} />
      <div className="grid" key={picked.id}>
        {[['spectate', 'Spectate'], ['gotoPlayer', 'Go to'], ['bringPlayer', 'Bring'], ['addToAdmin', 'Make admin'], ['addToWhiteList', 'Whitelist'], ['addToUnban', 'Allow unban']].map(([n, l]) => <Act key={n} name={n} data={data}>{l}</Act>)}
        <Act danger name="kickPlayer" data={data}>Kick</Act><Act danger name="ban" data={data}>Ban</Act>
      </div>
    </div> : <p>Select a player to manage them.</p>}
  </div>
}
function Records({ type }) {
  const [get, event, field, remove, payload, label] = records[type]
  const [rows, setRows] = useState([])
  const [meta, setMeta] = useState({ page: 1, pageSize: 25, total: 0 })
  const [search, setSearch] = useState('')
  const [page, setPage] = useState(1)
  const load = () => nui(get, { page, pageSize: 25, search })
  useMessage(m => { if (m.action === event) { setRows(m[field] || []); setMeta(m.meta || meta) } })
  useEffect(() => { load() }, [page, search])
  return <>
    <input placeholder="Search" value={search} onChange={e => { setSearch(e.target.value); setPage(1) }} />
    {rows.length === 0 && <p>No records found.</p>}
    {rows.map(r => <div className="row" key={r.BANID || r.id}>
      <span>{r.PLAYER_NAME || r.player_name || 'Unknown'}<small>{r.REASON || r.identifier || r.LICENSE}</small></span>
      <Act danger name={remove} data={payload(r)} after={load}>{label}</Act></div>)}
    <div className="bar">
      <button disabled={page <= 1} onClick={() => setPage(page - 1)}>Previous</button>
      <span>Page {meta.page} of {Math.max(1, Math.ceil(meta.total / meta.pageSize))}</span>
      <button disabled={page * meta.pageSize >= meta.total} onClick={() => setPage(page + 1)}>Next</button>
    </div>
  </>
}
function Teleport() {
  const [c, setC] = useState({ x: '', y: '', z: '' })
  const [live, setLive] = useState(null)
  useMessage(m => m.action === 'updatePlayerCoords' && setLive(m.location))
  return <>
    <div className="bar">{['x', 'y', 'z'].map(k => <input key={k} type="number" placeholder={k} value={c[k]} onChange={e => setC({ ...c, [k]: e.target.value })} />)}</div>
    <div className="grid"><Act name="teleportToCoords" data={c}>Teleport to coordinates</Act><Act name="teleportToWaypoint">Teleport to waypoint</Act><Act name="getPlayerCoords">Show my coordinates</Act></div>
    {live && <p className="coords">{JSON.stringify(live)}</p>}
  </>
}
function VueHost() {
  const ref = useRef(null)
  useEffect(() => {
    const el = document.createElement('div')
    ref.current.appendChild(el)
    const app = createApp(Protections)
    app.mount(el)
    return () => { app.unmount(); el.remove() }
  }, [])
  return <div ref={ref} />
}
function Spawn() {
  const [name, setName] = useState('')
  const [target, setTarget] = useState('')
  return <div className="bar">
    <input placeholder="Vehicle model" value={name} onChange={e => setName(e.target.value)} />
    <input placeholder="Player ID (empty = me)" value={target} onChange={e => setTarget(e.target.value)} />
    <Act name={target ? 'spawnVehicleOthers' : 'spawnVehicleForSelf'} data={{ vehicleName: name, targetId: +target || undefined }}>Spawn</Act>
  </div>
}
function Panel() {
  const [open, setOpen] = useState(!window.GetParentResourceName)
  const [tab, setTab] = useState('Dashboard')
  const close = () => { setOpen(false); nui('onCloseMenu') }
  useMessage(m => {
    if (m.action === 'openUI') setOpen(true)
    if (m.action === 'forceClose') setOpen(false)
  })
  useEffect(() => {
    const on = e => e.key === 'Escape' && open && close()
    window.addEventListener('keydown', on)
    return () => window.removeEventListener('keydown', on)
  })
  if (!open) return null
  return <main>
    <nav><h1><img src="assists/logo.png" alt="" />WaterAC</h1>{tabs.map(t => <button key={t} className={t === tab ? 'on' : ''} onClick={() => setTab(t)}>{t}</button>)}</nav>
    <section>
      <header><h2>{tab}</h2><button onClick={close}>Close</button></header>
      <div className="body" key={tab}>
        {tab === 'Dashboard' && <Dashboard />}
        {tab === 'Players' && <Players />}
        {tab === 'Protections' && <VueHost />}
        {tab === 'Teleport' && <Teleport />}
        {tab === 'Vehicle' && <Spawn />}
        {actions[tab] && <div className="grid">{actions[tab].map(([n, l]) => <Act key={n} name={n} danger={tab === 'Server' || n === 'suicide'}>{l}</Act>)}</div>}
        {records[tab] && <Records type={tab} />}
      </div>
    </section>
  </main>
}
createRoot(document.getElementById('root')).render(<Panel />)
