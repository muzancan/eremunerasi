"use client";
import {useEffect,useRef,useState} from "react";
type Props={value:number;currency?:boolean;suffix?:string;duration?:number;className?:string};
export default function AnimatedNumber({value,currency=false,suffix="",duration=850,className=""}:Props){
 const [shown,setShown]=useState(0);const current=useRef(0);
 useEffect(()=>{let frame=0;let start=0;const from=current.current;const to=Number.isFinite(value)?value:0;const tick=(now:number)=>{if(!start)start=now;const p=Math.min((now-start)/duration,1);const next=from+(to-from)*(1-Math.pow(1-p,3));current.current=next;setShown(next);if(p<1)frame=requestAnimationFrame(tick)};frame=requestAnimationFrame(tick);return()=>cancelAnimationFrame(frame)},[value,duration]);
 const formatted=currency?new Intl.NumberFormat("id-ID",{style:"currency",currency:"IDR",maximumFractionDigits:0}).format(Math.round(shown)):new Intl.NumberFormat("id-ID",{maximumFractionDigits:1}).format(shown);
 return <span className={className} style={{fontVariantNumeric:"tabular-nums"}}>{formatted}{suffix}</span>;
}