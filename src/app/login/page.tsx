"use client";

import { FormEvent, PointerEvent, useEffect, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import { AlertCircle, Check, Eye, EyeOff, PlugZap, ShieldCheck } from "lucide-react";
import { createClient } from "@/lib/supabase/client";
import "./login.css";

export default function LoginPage() {
  const router = useRouter();
  const stageRef = useRef<HTMLElement>(null);
  const plugRef = useRef<HTMLDivElement>(null);
  const emailRef = useRef<HTMLInputElement>(null);
  const passwordRef = useRef<HTMLInputElement>(null);
  const buttonRef = useRef<HTMLButtonElement>(null);
  const timers = useRef<number[]>([]);
  const manualModeRef = useRef(false);
  const draggingRef = useRef(false);
  const dragOrigin = useRef({ x: 0, y: 0, left: 0, top: 0 });
  const [plugOffset, setPlugOffset] = useState({ x: 0, y: 0 });
  const [sceneSize, setSceneSize] = useState({ width: 1440, height: 780 });

  useEffect(() => {
    const scene = stageRef.current?.querySelector(".neon-scene");
    if (!scene) return;
    const measure = () => setSceneSize({ width: scene.clientWidth, height: scene.clientHeight });
    measure();
    const observer = new ResizeObserver(measure);
    observer.observe(scene);
    return () => observer.disconnect();
  }, []);
  const [plugged, setPlugged] = useState(false);
  const [isDragging, setIsDragging] = useState(false);
  const [socketReady, setSocketReady] = useState(false);
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [showPassword, setShowPassword] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [cardOn, setCardOn] = useState(false);
  const [formOn, setFormOn] = useState(false);
  const [connected, setConnected] = useState(false);
  const [introVisible, setIntroVisible] = useState(true);
  const [introLeaving, setIntroLeaving] = useState(false);

  useEffect(() => {
    const leave = window.setTimeout(() => setIntroLeaving(true), 1450);
    const remove = window.setTimeout(() => setIntroVisible(false), 2050);
    return () => { window.clearTimeout(leave); window.clearTimeout(remove); };
  }, []);

  function stopDemo() {
    if (manualModeRef.current) return;
    manualModeRef.current = true;
    timers.current.forEach(clearTimeout);
  }

  function onPlugPointerDown(event: PointerEvent<HTMLDivElement>) {
    if (connected) return;
    stopDemo();
    draggingRef.current = true;
    setIsDragging(true);
    event.currentTarget.setPointerCapture(event.pointerId);
    dragOrigin.current = { x: event.clientX, y: event.clientY, left: plugOffset.x, top: plugOffset.y };
    event.preventDefault();
  }

  function onPlugPointerMove(event: PointerEvent<HTMLDivElement>) {
    if (!draggingRef.current || !stageRef.current || !plugRef.current) return;
    const scene = stageRef.current.querySelector(".neon-scene");
    if (!scene) return;
    const dx = event.clientX - dragOrigin.current.x;
    const dy = event.clientY - dragOrigin.current.y;
    const minX = -scene.clientWidth * .66; const maxX = scene.clientWidth * .12;
    const minY = -scene.clientHeight * .15; const maxY = scene.clientHeight * .58;
    setPlugOffset({
      x: Math.max(minX, Math.min(maxX, dragOrigin.current.left + dx)),
      y: Math.max(minY, Math.min(maxY, dragOrigin.current.top + dy)),
    });
    const socket = stageRef.current.querySelector(".neon-socket")?.getBoundingClientRect();
    setSocketReady(!!socket && event.clientX >= socket.left - 58 && event.clientX <= socket.right + 58 && event.clientY >= socket.top - 48 && event.clientY <= socket.bottom + 48);
  }

  function onPlugPointerUp() {
    if (!draggingRef.current || !stageRef.current || !plugRef.current) return;
    draggingRef.current = false;
    setIsDragging(false);
    setSocketReady(false);
    const plug = plugRef.current.getBoundingClientRect();
    const socket = stageRef.current.querySelector(".neon-socket")?.getBoundingClientRect();
    if (!socket) return;
    const pinTipX = plug.left - 13;
    const pinMidY = plug.top + plug.height / 2;
    const socketCenterX = socket.left + socket.width / 2;
    const socketCenterY = socket.top + socket.height / 2;
    const near = Math.abs(pinTipX - socketCenterX) < 72 && Math.abs(pinMidY - socketCenterY) < 58;
    if (near) {
      const targetLeft = socketCenterX + 13; const targetTop = socket.top + socket.height / 2 - plug.height / 2; setPlugOffset({ x: plugOffset.x + targetLeft - plug.left, y: plugOffset.y + targetTop - plug.top });
      setPlugged(true);
      setCardOn(true);
      window.setTimeout(() => setFormOn(true), 550);
    } else {
      setPlugOffset({ x: 0, y: 0 });
      setSocketReady(false);
      setPlugged(false);
      setCardOn(false);
      setFormOn(false);
    }
  }

  function unplug(event: PointerEvent<HTMLDivElement>) {
    if (!plugged || draggingRef.current) return;
    stopDemo();
    setPlugged(false);
    setSocketReady(false);
    setCardOn(false);
    setFormOn(false);
    setConnected(false);
    setEmail("");
    setPassword("");
    setPlugOffset({ x: 0, y: 0 });
    event.preventDefault();
  }

  function wakeForm() {
    stopDemo();
    if (!plugged) return;
    setCardOn(true);
    setFormOn(true);
  }

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!plugged) return;
    stopDemo();
    setBusy(true);
    setError("");
    try {
      const { error: authError } = await createClient().auth.signInWithPassword({ email: email.trim(), password });
      if (authError) throw authError;
      setConnected(true);
      window.setTimeout(() => { router.replace("/"); router.refresh(); }, 850);
    } catch (err) {
      const message = err instanceof Error ? err.message.toLowerCase() : "";
      setError(message.includes("invalid login credentials")
        ? "Email atau kata sandi tidak sesuai. Periksa kembali lalu coba lagi."
        : message.includes("failed to fetch")
          ? "Koneksi ke server terganggu. Periksa internet lalu coba kembali."
          : "Tidak dapat masuk. Periksa data akun atau hubungi administrator.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <main className="neon-login-page">
      {introVisible && (
        <div className={`cyber-intro ${introLeaving ? "is-leaving" : ""}`} role="status" aria-label="Memuat Senayang Finance">
          <div className="cyber-intro-grid" />
          <div className="cyber-intro-scan" />
          <div className="cyber-intro-emblem" aria-hidden="true">
            <span className="intro-orbit intro-orbit-a" />
            <span className="intro-orbit intro-orbit-b" />
            <span className="intro-orbit intro-orbit-c" />
            <span className="intro-diamond"><i /></span>
            <span className="intro-signal intro-signal-one" />
            <span className="intro-signal intro-signal-two" />
          </div>
          <div className="cyber-intro-wordmark"><span>SENAYANG <em>{"///"}</em> FINANCE</span></div>
          <div className="cyber-intro-caption">SECURE ACCESS PROTOCOL <i /> INITIALIZING</div>
          <div className="cyber-intro-progress"><i /></div>
        </div>
      )}
      <section className={`neon-stage ${plugged ? "powered" : ""} ${socketReady ? "socket-ready" : ""} ${cardOn ? "card-on" : ""} ${formOn ? "form-on" : ""} ${connected ? "success-on" : ""}`} ref={stageRef}>
        <header className="neon-wall">
          <svg className="wall-cables" viewBox="0 0 600 260" preserveAspectRatio="none" aria-hidden="true">
            <path d="M-20 20 C80 20 60 150 190 130 S310 30 420 75 S520 180 630 145" />
            <path d="M480 -20 C460 60 520 80 500 160 S550 220 590 280" />
          </svg>
          <div className="cyber-portal-mark" aria-label="Senayang cyber portal">
            <span className="cyber-orbit orbit-one" /><span className="cyber-orbit orbit-two" />
            <span className="cyber-core"><i /></span>
            <b>SENAYANG <em>{"///"}</em> FINANCE</b>
            <small>SECURE ACCESS PROTOCOL <span className={plugged ? "status-connected" : "status-disconnected"} aria-live="polite">{plugged ? "— CONNECTED • LIVE" : "— NOT CONNECTED"}</span></small>
          </div>
          <div className="neon-tube" />
          <div className="neon-wall-caption">UPTD PUSKESMAS SENAYANG Â· SECURE STAFF ACCESS</div>
        </header>

        <section className="neon-scene">
          <div className="power-label">POWER</div>
          <div className="neon-socket"><i /><i /><b /></div>
          <div
            className={`neon-plug ${plugged ? "plug-in" : ""} ${isDragging ? "plug-dragging" : ""} ${socketReady ? "socket-near" : ""}`}
            ref={plugRef}
            style={{ transform: `translate3d(${plugOffset.x}px,${plugOffset.y}px,0)` }}
            onPointerDown={onPlugPointerDown}
            onPointerMove={onPlugPointerMove}
            onPointerUp={onPlugPointerUp}
            onPointerCancel={onPlugPointerUp}
            onDoubleClick={unplug}
            role="button"
            tabIndex={0}
            aria-label={plugged ? "Steker terpasang. Seret untuk mencabut." : "Seret steker ke stopkontak POWER"}
            title={plugged ? "Seret steker untuk mencabut" : "Klik dan seret ke stopkontak POWER"}
            onKeyDown={e => { if (e.key === "Enter" || e.key === " ") { stopDemo(); setPlugged(v => !v); setCardOn(!plugged); setFormOn(!plugged); setPlugOffset(plugged ? {x:0,y:0} : {x:29,y:0}); } }}
          ><PlugZap size={29} /><i /></div>
          <svg className="neon-cable" viewBox={`0 0 ${sceneSize.width} ${sceneSize.height}`} preserveAspectRatio="none" aria-hidden="true">
            {(() => {
              // Posisi dan panjang pegas mengikuti referensi visual: steker standby di kanan-atas,
              // koil menggantung pendek membentuk U/J. Titik pangkal kabel tetap di area kartu.
              const mobile = sceneSize.width <= 640;
              const tablet = sceneSize.width <= 900;
              const cardWidth = mobile
                ? Math.min(sceneSize.width * .88, 380)
                : tablet
                  ? Math.min(sceneSize.width * .44, 420)
                  : Math.min(480, Math.max(360, sceneSize.width * .32));
              const cardLeft = mobile ? (sceneSize.width - cardWidth) / 2 : sceneSize.width * .96 - cardWidth;
              const plugLeft = sceneSize.width * (mobile ? .58 : .585) + plugOffset.x;
              const plugTop = sceneSize.height * (mobile ? .12 : .10) + plugOffset.y;
              const startX = plugLeft + (mobile ? 44 : 54);
              const startY = plugTop + (mobile ? 19 : 23);
              const extended = plugged || isDragging;
              const cardHeight = mobile
                ? Math.min(430, sceneSize.height * .86)
                : tablet
                  ? Math.min(540, sceneSize.height * .84)
                  : Math.min(560, sceneSize.height * .82);
              const cardTop = (sceneSize.height - cardHeight) / 2;
              // Saat standby ujung kabel tetap dekat steker dan menggantung. Saat ditarik,
              // pegas memanjang menuju pangkal yang tersembunyi di belakang kartu login.
              const anchorX = extended ? cardLeft + 2 : startX + (mobile ? 72 : 104);
              const anchorY = extended ? cardTop + cardHeight * .30 : startY + (mobile ? 108 : 142);
              const dx = anchorX - startX;
              const dy = anchorY - startY;
              const turns = extended ? Math.max(18, Math.min(34, Math.round(Math.hypot(dx,dy) / 24))) : 17;
              const amplitude = extended ? 5.2 : 4.6;
              const samples = 960;
              const c1x = extended ? startX + dx * .24 : startX + dx * .08;
              const c2x = extended ? anchorX - dx * .28 : anchorX + dx * .20;
              const c1y = extended ? startY + Math.max(20, sceneSize.height * .12) : startY + dy * .72;
              const c2y = extended ? anchorY + Math.max(24, sceneSize.height * .13) : anchorY - dy * .12;

              const pointAt = (t: number) => {
                const u = 1 - t;
                const x = u*u*u*startX + 3*u*u*t*c1x + 3*u*t*t*c2x + t*t*t*anchorX;
                const y = u*u*u*startY + 3*u*u*t*c1y + 3*u*t*t*c2y + t*t*t*anchorY;
                const tx = 3*u*u*(c1x-startX) + 6*u*t*(c2x-c1x) + 3*t*t*(anchorX-c2x);
                const ty = 3*u*u*(c1y-startY) + 6*u*t*(c2y-c1y) + 3*t*t*(anchorY-c2y);
                const tangentLength = Math.max(1, Math.hypot(tx, ty));
                const nx = -ty / tangentLength;
                const ny = tx / tangentLength;
                const phase = t * turns * Math.PI * 2;
                const endFade = Math.min(1, t * 14, (1 - t) * 14);
                const coil = Math.sin(phase) * amplitude * endFade;
                return { x: x + nx * coil, y: y + ny * coil };
              };

              let springPath = "";
              for (let i = 0; i <= samples; i++) {
                const point = pointAt(i / samples);
                springPath += `${i === 0 ? "M" : "L"} ${point.x.toFixed(2)} ${point.y.toFixed(2)} `;
              }
              return <>
                <path className={plugged ? "cable-base cable-powered" : "cable-base cable-unpowered"} d={springPath} />
                <path className="cable-sheen" d={springPath} />
                <path className="electric-flow" d={springPath} />
              </>;
            })()}
          </svg>
          <div className="plug-hint">{plugged ? "POWER CONNECTED · DRAG TO UNPLUG" : "CLICK & DRAG THE PLUG TO POWER"}</div>

          <section className="neon-login-sign" aria-label="Form masuk portal" aria-hidden={!cardOn}>
            <span className="neon-led" />
            <div className="neon-login-content">
              <div className="neon-open">OPEN</div>
              <h2>WELCOME BACK</h2>
              <div className="neon-subtitle">{plugged ? "YOU'RE CONNECTED" : "AWAITING CONNECTION"}</div>
              <form onSubmit={submit} className="neon-form">
                <label>EMAIL<input ref={emailRef} type="email" autoComplete="username" placeholder="email@example.com" value={email} onFocus={wakeForm} onChange={e => setEmail(e.target.value)} required disabled={!plugged} /></label>
                <label>PASSWORD<div className="neon-password"><input ref={passwordRef} type={showPassword ? "text" : "password"} autoComplete="current-password" placeholder="••••••••" value={password} onFocus={wakeForm} onChange={e => setPassword(e.target.value)} required disabled={!plugged} /><button type="button" aria-label={showPassword ? "Sembunyikan kata sandi" : "Tampilkan kata sandi"} onClick={() => { wakeForm(); setShowPassword(v => !v); }} disabled={!plugged}>{showPassword ? <EyeOff size={14} /> : <Eye size={14} />}</button></div></label>
                {error && <div className="neon-error" role="alert"><AlertCircle size={13} />{error}</div>}
                <button ref={buttonRef} className="neon-signin" type="submit" disabled={!plugged || busy || connected}>{busy ? "CONNECTING..." : connected ? "CONNECTED" : "SIGN IN"}</button>
              </form>
              <div className="neon-form-footer">SECURE ACCESS Â· REGISTERED STAFF ONLY</div>
            </div>
            <div className="neon-success" aria-live="polite">
              <div className="success-ring"><Check size={29} /></div>
              <strong>CONNECTED</strong>
              <small>WELCOME TO THE SYSTEM</small>
            </div>
          </section>
          <div className="scene-footnote" aria-live="polite"><ShieldCheck size={11} /> {plugged ? "POWER CONNECTED · SECURE ACCESS READY" : "POWER DISCONNECTED · AWAITING CONNECTION"}</div>
        </section>
      </section>
      <div className="neon-page-footer">Â© 2026 UPTD Puskesmas Senayang Â· Kabupaten Lingga</div>
    </main>
  );
}






