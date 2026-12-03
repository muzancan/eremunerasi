"use client";
import {useEffect,useRef,type ReactNode} from "react";
export default function GlowCard({children,className="",reveal=true}:{children:ReactNode;className?:string;reveal?:boolean}){
 const ref=useRef<HTMLDivElement>(null);
 useEffect(()=>{const el=ref.current;if(!el)return;const fine=window.matchMedia("(hover: hover) and (pointer: fine) and (min-width: 900px)").matches;let observer:IntersectionObserver|undefined;
 if(reveal&&"IntersectionObserver"in window){observer=new IntersectionObserver(([entry])=>{if(entry.isIntersecting){el.classList.add("is-visible");observer?.unobserve(el)}},{threshold:.12});observer.observe(el)}else el.classList.add("is-visible");
 const move=(e:PointerEvent)=>{if(!fine)return;const r=el.getBoundingClientRect();const x=(e.clientX-r.left)/r.width;const y=(e.clientY-r.top)/r.height;el.style.setProperty("--mx",x*100+"%");el.style.setProperty("--my",y*100+"%");el.style.setProperty("--rx",(0.5-y)*6+"deg");el.style.setProperty("--ry",(x-0.5)*6+"deg")};
 const leave=()=>{el.style.setProperty("--rx","0deg");el.style.setProperty("--ry","0deg")};
 el.addEventListener("pointermove",move);el.addEventListener("pointerleave",leave);
 return()=>{observer?.disconnect();el.removeEventListener("pointermove",move);el.removeEventListener("pointerleave",leave)}
 },[reveal]);
 return <div ref={ref} className={["aurora-glow-card",reveal?"aurora-reveal":"",className].join(" ")}>{children}</div>;
}