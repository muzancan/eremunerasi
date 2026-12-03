"use client";
import { useCallback, useEffect, useRef, useState } from "react";
import { createClient } from "@/lib/supabase/client";
const IDLE_LIMIT = 30 * 60 * 1000;
const WARNING_BEFORE = 2 * 60 * 1000;
const STORAGE_KEY = "e-remunerasi:last-activity";
export default function SessionGuard() {
 const db=useRef<ReturnType<typeof createClient>|null>(null);
 const [remaining,setRemaining]=useState<number|null>(null), signingOut=useRef(false);
 const signOut=useCallback(async()=>{if(signingOut.current)return;signingOut.current=true;try{await (db.current??=createClient()).auth.signOut();}finally{localStorage.removeItem(STORAGE_KEY);window.location.replace("/login?reason=idle");}},[]);
 useEffect(()=>{db.current=createClient();const events:(keyof WindowEventMap)[]=["pointerdown","keydown","scroll","touchstart","mousemove"];
 const mark=()=>{if(document.visibilityState!=="visible"||signingOut.current)return;localStorage.setItem(STORAGE_KEY,String(Date.now()));setRemaining(null);};
 const last=()=>{const n=Number(localStorage.getItem(STORAGE_KEY)||0);return Number.isFinite(n)&&n>0?n:Date.now();};
 if(!localStorage.getItem(STORAGE_KEY))mark();
 const storage=(e:StorageEvent)=>{if(e.key===STORAGE_KEY)setRemaining(null);};
 events.forEach(e=>window.addEventListener(e,mark,{passive:true}));window.addEventListener("storage",storage);
 const timer=window.setInterval(()=>{const left=IDLE_LIMIT-(Date.now()-last());if(left<=0){void signOut();return;}setRemaining(left<=WARNING_BEFORE?left:null);},1000);
 return()=>{events.forEach(e=>window.removeEventListener(e,mark));window.removeEventListener("storage",storage);window.clearInterval(timer);};
 },[signOut]);
 if(remaining===null)return null;const m=Math.floor(remaining/60000),s=Math.floor(remaining%60000/1000);
 return <div role="alertdialog" aria-modal="true" aria-labelledby="session-warning-title" className="session-warning-backdrop"><section className="session-warning-card"><div className="session-warning-symbol">⌛</div><h2 id="session-warning-title">Sesi akan berakhir</h2><p>Anda tidak terdeteksi aktif. Demi keamanan, sistem akan logout otomatis dalam:</p><strong className="session-countdown">{m}:{String(s).padStart(2,"0")}</strong><button type="button" onClick={()=>{localStorage.setItem(STORAGE_KEY,String(Date.now()));setRemaining(null);}}>Tetap Masuk</button><button type="button" className="session-logout" onClick={()=>void signOut()}>Logout Sekarang</button></section></div>;
}
