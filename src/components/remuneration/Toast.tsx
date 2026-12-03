"use client";
import {useEffect} from "react";
import {CheckCircle2} from "lucide-react";
export default function Toast({message,onClose}:{message:string;onClose?:()=>void}){
 useEffect(()=>{if(!message||!onClose)return;const t=window.setTimeout(onClose,3200);return()=>window.clearTimeout(t)},[message,onClose]);
 if(!message)return null;
 return <div className="aurora-toast" role="status" aria-live="polite"><CheckCircle2 size={18}/><span>{message==="Data periode berhasil diperbarui."?"Data diperbarui":message}</span></div>;
}