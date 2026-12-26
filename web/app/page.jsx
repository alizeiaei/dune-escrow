'use client'

import { useState, useRef } from 'react'
import { ArrowRight, Check, CircleHelp, LockKeyhole, RotateCcw, Clock3, X,
  UserRound, History, FastForward, BadgeCheck, Scale } from 'lucide-react'
import { steps, endings, limit, format, activity, label, snapshot, move } from './model.mjs'

function Landscape() {
  return <svg className="art" viewBox="0 0 760 260" preserveAspectRatio="xMaxYMid slice" aria-hidden="true">
    <defs>
      <linearGradient id="sun" x2="0" y2="1">
        <stop stopColor="#ffe7a9"/><stop offset="1" stopColor="#eda671"/>
      </linearGradient>
    </defs>
    <circle cx="551" cy="115" r="73" fill="url(#sun)" />
    {[['#285953','#79a692','M-50 150 Q140 45 344 138 T790 51'],
      ['#1a4742','#adc0a0','M-40 215 C210 250 270 16 519 130 S687 185 835 144'],
      ['#103933','#80ae91','M-50 168 C221 91 267 312 512 174 S744 120 852 156'],
      ['#0c302c','#729b84','M-50 181 C244 157 320 107 528 208 S745 156 832 143']
    ].map(([fill, stroke, d], j) => <g key={fill}>
      <path d={d + ' V520 H-50 Z'} fill={fill}/>
      {Array.from({ length: 28 }, (_, i) =>
        <path key={i} d={d} transform={'translate(0 '+(6.6*i)+')'} fill="none" stroke={stroke} strokeWidth=".95" opacity={0.76 - j * .06}/>)}
    </g>)}
  </svg>
}

function Guide({ reference }) {
  return <dialog ref={reference} aria-labelledby="guide-title">
    <div className="row"><h2 id="guide-title">How it works</h2><button aria-label="Close guide" onClick={()=>reference.current.close()}><X/></button></div>
    <p>Follow one sample job. Each action switches to the next participant. Reset to begin with the client’s deposit.</p>
    <ol>
      <li><b>Delivery · 7 days</b> — The freelancer can submit a delivery hash or return the deposit. A missed deadline refunds the client.</li>
      <li><b>Review · 3 days</b> — The client approves or disputes. No response means the freelancer can collect the full amount.</li>
      <li><b>Dispute · 5 days</b> — The arbiter assigns the payout. If time runs out, the parties split the deposit equally.</li>
    </ol>
    <p>At a deadline anyone can call <code>settleExpired()</code>. The demo combines advancing time and calling it into one action.</p>
    <small>Offline replay of Foundry tests. No wallet, live transactions or real tokens. A hash identifies the delivery but cannot verify its quality.</small>
  </dialog>
}

function Allocation({ result }) {
  return <div className="allocation">{[['Freelancer',result.seller], ['Client',result.buyer]].map(([role, amount]) =>
    <div key={role}><span>{role}</span><b>{format(amount)} DUNE</b></div>)}</div>
}

export default function App() {
  const [path, setPath] = useState(['ready','funded'])
  const [pct, setPct] = useState(50)
  const guide = useRef(null)
  const key = path.at(-1)
  const state = snapshot(key)
  const closed = state.stage === 4
  const { role, heading, body, primary, next, secondary, other, timeout } = steps[key] ?? {}
  const award = 'award'+pct
  const go = to => setPath(move(path, to, pct))
  function reset() { setPath(['ready']); setPct(50) }
  const status = ['Awaiting funds', 'Funded', 'In review', 'Disputed', 'Settled'][state.stage]
  return <>
    <header><div className="wrap row">
      <div className="brand"><svg width="35" height="32" viewBox="0 0 36 32" fill="currentColor" aria-hidden="true">
        <path d="M1 22 13 3c2-3 5-3 7 0l3 5C14 7 11 20 1 22Zm0 6C13 26 16 9 25 12l4 7C17 16 17 34 1 28Zm18 2c5-5 7-10 12-7l4 7Z"/>
      </svg>Dune <span>Escrow</span></div>
      <nav><span className="local"><i/>Local demo</span>
        <button onClick={()=>guide.current.showModal()} aria-label="How it works"><CircleHelp/><span>How it works</span></button>
        <button className="outline" onClick={reset}><RotateCcw/>Reset</button>
      </nav>
    </div></header>
    <main className="wrap">
      <div className="eyebrow">Freelance agreement &nbsp; / &nbsp; DE–001</div>
      <div className="title"><h1>Brand identity design</h1><span className={'badge s'+state.stage}><i/>{status}</span></div>
      <section className="hero">
        <Landscape/>
        <div className="balance">
          <div className="line">{closed ? <BadgeCheck/> : <LockKeyhole/>}{closed ? 'Total settled' : state.stage ? 'Held in escrow' : 'Agreement value'}</div>
          <div className="amount">{format(state.held || snapshot('funded').held)} <span>DUNE</span></div>
          <div className="line time"><Clock3/>{timeout ? limit[key][0]+' deadline in '+state.days+' days' : closed ? 'Settled on day '+state.day+' · 0 DUNE held' : 'Delivery starts after funding'}</div>
        </div>
      </section>
      <div className="grid">
        <section className="panel action" aria-live="polite">
          {closed ? <>
            <div className="eyebrow"><BadgeCheck/> Final settlement</div>
            <h2>{label(key)}</h2><p>{(endings[key] ?? endings.award)[1]}</p>
            <Allocation result={state}/>
            <button className="primary" onClick={reset}><RotateCcw/>Start again</button>
          </> : <>
            <div className="eyebrow">{role==='Arbiter'?<Scale/>:<UserRound/>} Acting as {role}</div>
            <h2>{heading}</h2><p>{body}</p>
            {key==='disputed' && <>
              <label htmlFor="share" className="row">Freelancer’s share <b>{pct}%</b></label>
              <input id="share" type="range" min="0" max="100" step="5" value={pct} onChange={e=>setPct(Number(e.target.value))}/>
              <Allocation result={snapshot(award)}/>
            </>}
            <div className="buttons">
              <button className="primary" onClick={()=>go(next==='award'?award:next)}>{primary}<ArrowRight/></button>
              {secondary && <button className="outline" onClick={()=>go(other)}>{secondary}</button>}
            </div>
            {timeout && <div className="timeout">
              <button onClick={()=>go(timeout)}><FastForward/>Skip to deadline &amp; settle</button><small>{limit[key][1]}</small>
            </div>}
          </>}
        </section>
        <section className="panel">
          <h3><History/>Activity</h3>
          <ol className="log">{path.slice().reverse().map((id, i)=>
            <li key={id}><span className="dot"><Check/></span>
              <div><b>{label(id)}</b><small>{activity(id)}</small></div>
              <small>Day {snapshot(id).day}</small>
            </li>)}</ol>
          {state.hash && <details><summary>Delivery hash</summary><code>{state.hash}</code></details>}
        </section>
      </div>
      <footer className="row"><span>Solidity &nbsp; / &nbsp; ERC-20 &nbsp; / &nbsp; Foundry</span><span>Simulated transactions · No real funds</span></footer>
    </main>
    <Guide reference={guide}/>
  </>
}
