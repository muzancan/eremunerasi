"use client";
import {Clock3,Sparkles} from "lucide-react";
export default function EmptyState({title="Belum tersedia",description="Menunggu realisasi BPJS"}:{title?:string;description?:string}){
 return <div className="aurora-empty"><span className="empty-icon"><Clock3 size={20}/></span><div><b>{title}</b><p>{description}</p></div><Sparkles className="empty-sparkle" size={18}/></div>;
}