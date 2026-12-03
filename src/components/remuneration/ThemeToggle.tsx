"use client";
import {useEffect} from "react";
import {Moon} from "lucide-react";
export default function ThemeToggle(){
 useEffect(()=>{const saved=localStorage.getItem("remu-theme");const next=saved?saved==="dark":window.matchMedia("(prefers-color-scheme: dark)").matches;document.documentElement.dataset.remuTheme=next?"dark":"light"},[]);
 const toggle=()=>{const next=document.documentElement.dataset.remuTheme!=="dark";document.documentElement.dataset.remuTheme=next?"dark":"light";localStorage.setItem("remu-theme",next?"dark":"light")};
 return <button type="button" className="aurora-theme-toggle" onClick={toggle} aria-label="Ganti tema terang atau gelap" title="Ganti tema"><Moon size={16}/></button>;
}