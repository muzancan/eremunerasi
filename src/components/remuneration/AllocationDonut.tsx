"use client";
import AnimatedNumber from "./AnimatedNumber";
type Segment={id:string;label:string;percent:number;amount:number;color:string;description:string};
export default function AllocationDonut({amount,available}:{amount:number;available:boolean}){
 const segments:Segment[]=[
  {id:"ready",label:"Kesiapsiagaan",percent:18,amount:amount*.18,color:"#0d9b78",description:"30% dari pool Jaspel"},
  {id:"contribution",label:"Kontribusi",percent:42,amount:amount*.42,color:"#8b5cf6",description:"70% dari pool Jaspel"},
  {id:"outside",label:"Di luar pool Jaspel",percent:40,amount:amount*.4,color:"#94a3b8",description:"Tidak masuk alokasi jasa pelayanan"}
 ];
 return <div className="allocation-visual">
  <div className="allocation-total-row"><div><span>Total penerimaan BPJS</span><strong>{available?<AnimatedNumber value={amount} currency duration={700}/>:"Menunggu realisasi"}</strong></div><span className="allocation-total-badge">100%</span></div>
  <div className="allocation-stack" role="img" aria-label="Komposisi penerimaan: kesiapsiagaan 18 persen, kontribusi 42 persen, di luar pool Jaspel 40 persen">
   {segments.map(s=><div key={s.id} style={{width:s.percent+"%",background:s.color}} title={s.label+" "+s.percent+"%"} />)}
  </div>
  <div className="allocation-breakdown">
   {segments.map(s=><article className="allocation-breakdown-card" key={s.id}>
    <div className="allocation-card-heading"><span className="allocation-card-dot" style={{background:s.color}}/><b>{s.label}</b><strong>{s.percent}%</strong></div>
    <p>{s.description}</p>
    <div className="allocation-card-value">{available?<AnimatedNumber value={s.amount} currency duration={700}/>:"—"}</div>
    <small>dari total penerimaan</small>
   </article>)}
  </div>
 </div>;
}
