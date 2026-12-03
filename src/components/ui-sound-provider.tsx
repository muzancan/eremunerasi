"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { Volume2, VolumeX, SlidersHorizontal, X } from "lucide-react";

type SoundKind = "click" | "navigate" | "select" | "success" | "error";
type SoundSettings = { enabled: boolean; volume: number };
const STORAGE_KEY = "e-remunerasi-ui-sound-v1";

function readSettings(): SoundSettings {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) {
      const parsed = JSON.parse(raw) as Partial<SoundSettings>;
      return { enabled: parsed.enabled !== false, volume: Math.min(1, Math.max(0, Number(parsed.volume ?? 0.34))) };
    }
  } catch { /* storage may be unavailable */ }
  return { enabled: true, volume: 0.34 };
}

export default function UiSoundProvider() {
  const [settings, setSettings] = useState<SoundSettings>({ enabled: true, volume: 0.34 });
  const [open, setOpen] = useState(false);
  const [ready, setReady] = useState(false);
  const audioRef = useRef<AudioContext | null>(null);
  const lastSoundRef = useRef(0);

  useEffect(() => {
    const timer = window.setTimeout(() => {
      setSettings(readSettings());
      setReady(true);
    }, 0);
    return () => window.clearTimeout(timer);
  }, []);

  useEffect(() => {
    if (ready) {
      try { localStorage.setItem(STORAGE_KEY, JSON.stringify(settings)); } catch { /* ignore */ }
    }
  }, [settings, ready]);

  const getAudio = useCallback(() => {
    if (typeof window === "undefined") return null;
    const AudioContextClass = window.AudioContext || (window as Window & { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
    if (!AudioContextClass) return null;
    if (!audioRef.current) audioRef.current = new AudioContextClass();
    if (audioRef.current.state === "suspended") void audioRef.current.resume();
    return audioRef.current;
  }, []);

  const play = useCallback((kind: SoundKind) => {
    if (!settings.enabled || settings.volume <= 0) return;
    const now = performance.now();
    if (now - lastSoundRef.current < 55) return;
    lastSoundRef.current = now;
    const ctx = getAudio();
    if (!ctx) return;
    const master = ctx.createGain();
    master.gain.setValueAtTime(0.0001, ctx.currentTime);
    master.gain.exponentialRampToValueAtTime(Math.max(0.0001, settings.volume * 0.19), ctx.currentTime + 0.012);
    master.gain.exponentialRampToValueAtTime(0.0001, ctx.currentTime + (kind === "navigate" ? 0.24 : 0.17));
    master.connect(ctx.destination);

    const tones: Record<SoundKind, { f: number[]; wave: OscillatorType; duration: number }> = {
      click: { f: [620], wave: "sine", duration: 0.075 },
      navigate: { f: [520, 780], wave: "sine", duration: 0.19 },
      select: { f: [880], wave: "triangle", duration: 0.09 },
      success: { f: [660, 880, 1100], wave: "sine", duration: 0.3 },
      error: { f: [260, 190], wave: "triangle", duration: 0.22 },
    };
    const tone = tones[kind];
    tone.f.forEach((frequency, index) => {
      const oscillator = ctx.createOscillator();
      const gain = ctx.createGain();
      const start = ctx.currentTime + index * (kind === "success" ? 0.075 : 0.045);
      oscillator.type = tone.wave;
      oscillator.frequency.setValueAtTime(frequency, start);
      if (kind === "error") oscillator.frequency.exponentialRampToValueAtTime(frequency * 0.88, start + 0.12);
      gain.gain.setValueAtTime(0.0001, start);
      gain.gain.exponentialRampToValueAtTime(0.75, start + 0.009);
      gain.gain.exponentialRampToValueAtTime(0.0001, start + tone.duration / tone.f.length + 0.045);
      oscillator.connect(gain);
      gain.connect(master);
      oscillator.start(start);
      oscillator.stop(start + tone.duration / tone.f.length + 0.06);
    });
  }, [getAudio, settings.enabled, settings.volume]);

  useEffect(() => {
    if (!ready) return;
    const onClick = (event: MouseEvent) => {
      const target = event.target;
      if (!(target instanceof Element)) return;
      if (target.closest("[data-sound-control], [data-sound='off'], [disabled], [aria-disabled='true']")) return;
      const interactive = target.closest("a,button,[role='button'],[role='menuitem'],summary,label,select,input[type='checkbox'],input[type='radio']");
      if (!interactive) return;
      if (interactive instanceof HTMLAnchorElement) {
        play("navigate");
      } else if (interactive instanceof HTMLSelectElement || interactive instanceof HTMLLabelElement || interactive.matches("input[type='checkbox'],input[type='radio']")) {
        play("select");
      } else {
        play("click");
      }
    };
    const onChange = (event: Event) => {
      const target = event.target;
      if (target instanceof HTMLSelectElement) play("select");
    };
    const onCustom = (event: Event) => {
      const kind = (event as CustomEvent<SoundKind>).detail;
      if (["success", "error", "navigate", "select", "click"].includes(kind)) play(kind);
    };
    document.addEventListener("click", onClick, true);
    document.addEventListener("change", onChange, true);
    window.addEventListener("ui-sound", onCustom);
    return () => {
      document.removeEventListener("click", onClick, true);
      document.removeEventListener("change", onChange, true);
      window.removeEventListener("ui-sound", onCustom);
    };
  }, [play, ready]);

  useEffect(() => () => { void audioRef.current?.close(); }, []);

  return (
    <div className="ui-sound-dock" data-sound-control>
      {open && (
        <section className="ui-sound-panel" aria-label="Pengaturan efek suara">
          <header><div><b>UI Sound Experience</b><small>Efek suara interaksi portal</small></div><button type="button" aria-label="Tutup pengaturan suara" onClick={() => setOpen(false)}><X size={16}/></button></header>
          <div className="ui-sound-switch-row"><span><b>Efek suara</b><small>{settings.enabled ? "Aktif di seluruh halaman" : "Dinonaktifkan"}</small></span><button type="button" role="switch" aria-checked={settings.enabled} className={`ui-sound-switch ${settings.enabled ? "is-on" : ""}`} onClick={() => setSettings(s => ({ ...s, enabled: !s.enabled }))}><i/></button></div>
          <label className="ui-sound-volume"><span>Volume <b>{Math.round(settings.volume * 100)}%</b></span><input aria-label="Volume efek suara" type="range" min="0" max="1" step="0.01" value={settings.volume} onChange={e => setSettings(s => ({ ...s, volume: Number(e.target.value) }))}/></label>
          <button className="ui-sound-preview" type="button" onClick={() => play("success")} disabled={!settings.enabled}>▶　Dengarkan contoh suara</button>
          <small className="ui-sound-hint">Suara mulai aktif setelah interaksi pertama dengan halaman.</small>
        </section>
      )}
      <button className="ui-sound-trigger" type="button" aria-label="Pengaturan efek suara" aria-expanded={open} onClick={() => setOpen(v => !v)}>
        {settings.enabled ? <Volume2 size={18}/> : <VolumeX size={18}/>}<span>Sound</span><SlidersHorizontal size={13}/>
      </button>
    </div>
  );
}
