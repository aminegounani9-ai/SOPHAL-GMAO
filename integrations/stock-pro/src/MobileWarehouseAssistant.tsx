import { useEffect, useMemo, useRef, useState } from "react";
import { Activity, AlertTriangle, BarChart3, CalendarDays, Camera, CheckCircle2, ChevronRight, ClipboardCheck, ClipboardList, Gauge, PackageCheck, RotateCw, Search, Smartphone, Warehouse, Wrench, X, ShieldCheck } from "lucide-react";
import SpareParts from "./SpareParts";
import EngineeringApp from "../../../src/EngineeringApp";
import EquipmentManagement from "./EquipmentManagement";
import { supabase } from "./lib/supabase";
import { fetchAllRows } from "./lib/fetchAllRows";
import { applyAssignedScopeFilter } from "./lib/assignmentScope";
import ModalPortal from "./ModalPortal";
import { BrowserMultiFormatReader } from "@zxing/browser";
import "./MobileWarehouseAssistant.css";

type Props = {
  theme?:"light"|"dark";
  companyId:string; products:any[]; categories:any[]; warehouses:any[];
  myScopes?:any[]; role:string; access:any; lang:"fr"|"en"|"ar"; searchTerm?:string;
  initialEquipmentId?:string|null; initialProductId?:string|null; onClearScanContext?:()=>void; onNavigate?:(page:any)=>void; canRequestParts?:boolean; canReportBreakdown?:boolean; canManageEquipmentParts?:boolean; canDeleteEquipmentParts?:boolean; onReportBreakdown?:(equipmentId:string)=>void; onSaved:()=>Promise<void>;
};

export default function MobileWarehouseAssistant(props:Props) {
  const {lang,products,warehouses,access}=props;
  const [scanOpen,setScanOpen]=useState(false);
  const [activeAction,setActiveAction]=useState<"breakdowns"|"pm"|"operating"|"requests"|"stats"|"equipment"|"dashboard"|"breakdownList"|"parts"|"sop"|null>(null);
  // One explicit screen state prevents stale equipment props from winning over a rescan.
  const [mobileView,setMobileView]=useState<"home"|"scanner"|"equipment">(props.initialEquipmentId?"equipment":"home");
  const scanOpenRef=useRef(false);
  const scanLookupBusyRef=useRef(false);
  const [scanError,setScanError]=useState("");
  const [scanValue,setScanValue]=useState("");
  const [manualSearch,setManualSearch]=useState("");
  const [selectedProductId,setSelectedProductId]=useState<string|null>(props.initialProductId||null);
  const [equipmentRows,setEquipmentRows]=useState<any[]>([]);
  const [unitNames,setUnitNames]=useState<Record<string,string>>({});
  const [selectedEquipmentId,setSelectedEquipmentId]=useState<string|null>(props.initialEquipmentId||null);
  const [requestEquipmentId,setRequestEquipmentId]=useState<string|null>(props.initialEquipmentId||null);
  const initialEquipmentAppliedRef=useRef(false);
  const [equipmentLoading,setEquipmentLoading]=useState(true);
  // Apply the navigation-provided equipment only once. Do not restore a stale
  // parent value after the user has closed it or started a fresh scan.
  useEffect(()=>{if(!initialEquipmentAppliedRef.current&&props.initialEquipmentId){initialEquipmentAppliedRef.current=true;setSelectedEquipmentId(props.initialEquipmentId);setRequestEquipmentId(props.initialEquipmentId);setMobileView("equipment");}},[props.initialEquipmentId]);
  const [equipmentLoadError,setEquipmentLoadError]=useState("");
  const videoRef=useRef<HTMLVideoElement|null>(null);
  const streamRef=useRef<MediaStream|null>(null);
  const zxingRef=useRef<BrowserMultiFormatReader|null>(null);
  const scannerControlsRef=useRef<{stop:()=>void}|null>(null);
  const nativeScanFrameRef=useRef<number|null>(null);
  const cameraSessionRef=useRef(0);
  const cameraStartingRef=useRef(false);
  const [scanKey,setScanKey]=useState(0);
  const ar=lang==="ar", en=lang==="en";
  const t=ar
    ? {eyebrow:"مساعد GMAO للهاتف",title:"كل ما تحتاجه في يدك",sub:"ابحث عن قطعة، أرسل طلبك وتابع حالة التحضير والاستلام من الهاتف.",parts:"قطع الغيار",stores:"المخازن",access:"صلاحية الطلب",flow:"مسار بسيط",step1:"ابحث عن القطعة",step2:"أرسل الطلب",step3:"استلم بعد تأكيد المخزن",hint:"طلب القطعة لا يخصم من المخزون. الخصم يتم فقط عند تسجيل التسليم الفعلي من طرف أمين المخزن.",requests:"الطلبات والحجوزات",scan:"مسح المعدة أو قطعة الغيار",manual:"بحث يدوي",searchPlaceholder:"اكتب المرجع أو اسم القطعة",notFound:"لم يتم العثور على معدة أو قطعة بهذا الرمز",cameraError:"تعذر تشغيل الكاميرا. امسح رمز المعدة أو قطعة الغيار، أو استخدم البحث اليدوي.",choose:"اختيار",selected:"القطعة المختارة",close:"إغلاق"}
    : en
    ? {eyebrow:"MOBILE GMAO ASSISTANT",title:"Your GMAO, in your pocket",sub:"Find a spare part, submit a request and follow preparation and handover from your phone.",parts:"Spare parts",stores:"Warehouses",access:"Request access",flow:"Simple workflow",step1:"Find the part",step2:"Send your request",step3:"Collect after warehouse confirmation",hint:"Submitting a request does not reduce stock. Stock is deducted only when the storekeeper records the actual handover.",requests:"Requests & reservations",scan:"Scan equipment or a spare part",manual:"Manual search",searchPlaceholder:"Enter part number or name",notFound:"No equipment or spare part matches this code",cameraError:"Camera unavailable. Scan an equipment QR or spare-part barcode, or use manual search.",choose:"Select",selected:"Selected part",close:"Close"}
    : {eyebrow:"ASSISTANT GMAO MOBILE",title:"La GMAO, simplement depuis votre téléphone",sub:"Scannez un équipement, déclarez une panne, consultez les interventions et gérez vos demandes magasin depuis une interface simple et guidée.",parts:"Pièces référencées",stores:"Entrepôts",access:"Accès aux demandes",flow:"Un parcours simple",step1:"Rechercher la pièce",step2:"Envoyer la demande",step3:"Retirer après confirmation du magasin",hint:"Une demande ne diminue pas le stock. La sortie est enregistrée uniquement lors de la remise réelle par le magasinier.",requests:"Demandes & réservations",scan:"Scanner un équipement ou une pièce",manual:"Recherche manuelle",searchPlaceholder:"Saisir la référence ou le nom",notFound:"Aucun équipement ni aucune pièce ne correspond à ce code",cameraError:"Caméra indisponible. Scannez le QR d’un équipement ou le code-barres d’une pièce, ou utilisez la recherche manuelle.",choose:"Choisir",selected:"Pièce sélectionnée",close:"Fermer"};

  useEffect(()=>{
    let active=true;
    const loadEquipment=async()=>{
      if(!supabase){if(active)setEquipmentLoading(false);return;}
      setEquipmentLoading(true);setEquipmentLoadError("");
      let query:any=supabase!.from("org_equipment").select("id,equipment_tag,name,manufacturer,model,serial_number,location,site_id,unit_id,service_id,status,source_equipment_uuid,engineering_legacy_id").eq("company_id",props.companyId).order("name");
      if(!props.access?.isAdmin)query=applyAssignedScopeFilter(query,props.myScopes||[],{site:"site_id",service:"service_id",unit:"unit_id",equipment:"id"});
      const [equipmentResult,unitsResult]=await Promise.all([
        fetchAllRows(()=>query),
        fetchAllRows(()=>supabase!.from("iam_org_nodes").select("id,code,name").eq("company_id",props.companyId).eq("node_type","unit").eq("is_active",true))
      ]);
      if(!active)return;
      if(equipmentResult.error)setEquipmentLoadError(equipmentResult.error.message);else setEquipmentRows(equipmentResult.data||[]);
      if(!unitsResult.error)setUnitNames(Object.fromEntries((unitsResult.data||[]).map((u:any)=>[u.id,[u.code,u.name].filter(Boolean).join(" · ")])));
      setEquipmentLoading(false);
    };
    void loadEquipment();
    return()=>{active=false;};
  },[props.companyId,props.myScopes,props.access?.isAdmin]);
  const [cameraStarting,setCameraStarting]=useState(false);
  const [cameraReady,setCameraReady]=useState(false);
  const activateCamera=async()=>{
    if(cameraStartingRef.current||streamRef.current)return;
    cameraStartingRef.current=true;
    const session=++cameraSessionRef.current;
    setCameraStarting(true);setScanError("");setCameraReady(false);
    let pendingStream:MediaStream|null=null;
    try{
      if(!window.isSecureContext)throw new Error("https-required");
      if(!navigator.mediaDevices?.getUserMedia)throw new Error("camera-api-unavailable");
      pendingStream=await navigator.mediaDevices.getUserMedia({audio:false,video:{facingMode:{ideal:"environment"},width:{ideal:1280},height:{ideal:720}}});
      if(session!==cameraSessionRef.current||!scanOpenRef.current){pendingStream.getTracks().forEach(track=>track.stop());return;}
      const video=videoRef.current;
      if(!video){pendingStream.getTracks().forEach(track=>track.stop());throw new Error("video-not-mounted");}
      streamRef.current=pendingStream;
      video.setAttribute("playsinline","true");video.setAttribute("webkit-playsinline","true");
      video.muted=true;video.autoplay=true;video.srcObject=pendingStream;
      await new Promise<void>((resolve,reject)=>{
        if(video.readyState>=1){resolve();return;}
        const cleanup=()=>{video.removeEventListener("loadedmetadata",onReady);video.removeEventListener("error",onError);};
        const onReady=()=>{cleanup();resolve();};
        const onError=()=>{cleanup();reject(new Error("video-metadata-error"));};
        video.addEventListener("loadedmetadata",onReady,{once:true});
        video.addEventListener("error",onError,{once:true});
        window.setTimeout(()=>{cleanup();reject(new Error("video-metadata-timeout"));},8000);
      });
      if(session!==cameraSessionRef.current||!scanOpenRef.current||videoRef.current!==video)return;
      await video.play();
      if(session!==cameraSessionRef.current||!scanOpenRef.current)return;
      setCameraReady(true);
      // Native QR detection is used where supported; ZXing remains active as
      // the cross-browser and 1D-barcode fallback.
      const NativeBarcodeDetector=(window as any).BarcodeDetector;
      if(NativeBarcodeDetector){
        try{
          const detector=new NativeBarcodeDetector({formats:["qr_code"]});
          let nativeBusy=false;
          const detectFrame=async()=>{
            if(session!==cameraSessionRef.current||!scanOpenRef.current)return;
            if(!nativeBusy&&video.readyState>=2){
              nativeBusy=true;
              try{
                const found=await detector.detect(video);
                const value=found.find((item:any)=>item.rawValue)?.rawValue;
                if(value){void selectScannedCode(String(value).trim());return;}
              }catch(error){console.debug("Native QR detector fallback",error);}
              finally{nativeBusy=false;}
            }
            if(session===cameraSessionRef.current&&scanOpenRef.current){
              nativeScanFrameRef.current=window.requestAnimationFrame(()=>{void detectFrame();});
            }
          };
          nativeScanFrameRef.current=window.requestAnimationFrame(()=>{void detectFrame();});
        }catch(error){console.debug("Native QR detector unavailable",error);}
      }
      // Attach the already-authorized camera stream through ZXing's continuous
      // stream scanner. This keeps decoding active frame-after-frame (QR + 1D
      // barcodes), instead of relying on a one-shot video-element decode.
      const reader=new BrowserMultiFormatReader();
      (reader as any).timeBetweenDecodingAttempts=120;
      zxingRef.current=reader;
      const controls=await reader.decodeFromStream(pendingStream,video,(result,error)=>{
        if(session!==cameraSessionRef.current||!scanOpenRef.current)return;
        if(result?.getText()){
          void selectScannedCode(result.getText().trim());
          return;
        }
        // NotFound / checksum / format errors are normal while the camera is
        // looking for a code. Keep scanning; surface only unexpected failures.
        if(error && !["NotFoundException","ChecksumException","FormatException"].includes((error as any).constructor?.name||"")){
          console.warn("SOPHAL barcode decode warning",error);
        }
      });
      if(session!==cameraSessionRef.current||!scanOpenRef.current){
        controls.stop();
        return;
      }
      scannerControlsRef.current=controls;
    }catch(error){
      if(session===cameraSessionRef.current){
        const active=streamRef.current||pendingStream;
        active?.getTracks().forEach(track=>track.stop());
        streamRef.current=null;
        setCameraReady(false);
        const name=(error as any)?.name||"";
        setScanError(name==="NotAllowedError"?"Autorisation caméra refusée. Autorisez la caméra pour ce site dans les paramètres du navigateur.":name==="NotFoundError"?"Aucune caméra détectée sur cet appareil.":name==="NotReadableError"?"La caméra est déjà utilisée par une autre application.":!window.isSecureContext?"La caméra nécessite une connexion HTTPS.":"Impossible d’ouvrir la caméra. Vérifiez les autorisations du navigateur.");
        console.error("GSP camera activation failed",error);
      }
    }finally{
      if(session===cameraSessionRef.current){cameraStartingRef.current=false;setCameraStarting(false);}
    }
  };
  const scanTimerRef=useRef<number|undefined>(undefined);
  // Every scan session gets a fresh video element and camera lifecycle. The
  // session token prevents a late getUserMedia result from an old scan from
  // hijacking the camera after the user has already pressed Scan again.
  useEffect(()=>{
    if(!scanOpen)return;
    scanOpenRef.current=true;
    const timer=window.setTimeout(()=>{if(scanOpenRef.current&&!streamRef.current)void activateCamera();},180);
    return()=>{
      window.clearTimeout(timer);
      if(scanTimerRef.current)window.clearTimeout(scanTimerRef.current);
      cameraSessionRef.current++;
      cameraStartingRef.current=false;
      if(nativeScanFrameRef.current!==null)window.cancelAnimationFrame(nativeScanFrameRef.current);
      nativeScanFrameRef.current=null;
      scannerControlsRef.current?.stop();scannerControlsRef.current=null;
      try{(zxingRef.current as any)?.reset();}catch{}
      zxingRef.current=null;
      const video=videoRef.current;
      const active=streamRef.current||(video?.srcObject instanceof MediaStream?video.srcObject:null);
      active?.getTracks().forEach(track=>{try{track.stop();}catch{}});
      streamRef.current=null;
      if(video){try{video.pause();}catch{};video.srcObject=null;}
      setCameraReady(false);
      setCameraStarting(false);
      scanOpenRef.current=false;
    };
  },[scanOpen,scanKey]);
  useEffect(()=>()=>{cameraSessionRef.current++;cameraStartingRef.current=false;if(nativeScanFrameRef.current!==null)window.cancelAnimationFrame(nativeScanFrameRef.current);nativeScanFrameRef.current=null;scannerControlsRef.current?.stop();scannerControlsRef.current=null;(zxingRef.current as any)?.reset();streamRef.current?.getTracks().forEach(track=>track.stop());streamRef.current=null;},[]);
  const stopScanner=()=>{
    setMobileView(current=>current==="scanner"?"home":current);
    // Invalidate any pending permission/playback promise immediately.
    scanOpenRef.current=false;
    cameraSessionRef.current++;
    cameraStartingRef.current=false;
    // Stop decoding first, then release every camera track before hiding the
    // dialog. This is important on Android, where hiding the preview alone
    // can leave the camera indicator active.
    if(scanTimerRef.current)window.clearTimeout(scanTimerRef.current);
    scanTimerRef.current=undefined;
    if(nativeScanFrameRef.current!==null)window.cancelAnimationFrame(nativeScanFrameRef.current);
    nativeScanFrameRef.current=null;
    scannerControlsRef.current?.stop();scannerControlsRef.current=null;
    try{(zxingRef.current as any)?.reset();}catch(error){console.warn("Scanner reset failed",error);}
    zxingRef.current=null;
    const video=videoRef.current;
    const activeStream=streamRef.current || (video?.srcObject instanceof MediaStream ? video.srcObject : null);
    activeStream?.getTracks().forEach(track=>{try{track.stop();}catch{}});
    streamRef.current=null;
    if(video){try{video.pause();}catch{};video.srcObject=null;video.removeAttribute("src");}
    setCameraReady(false);
    setCameraStarting(false);
    setScanOpen(false);
  };
  useEffect(()=>{
    if(!scanOpen)return;
    const closeOnEscape=(event:KeyboardEvent)=>{if(event.key==="Escape"){event.preventDefault();stopScanner();}};
    document.addEventListener("keydown",closeOnEscape);
    return()=>document.removeEventListener("keydown",closeOnEscape);
  },[scanOpen]);
  const selectScannedCode=async(code:string)=>{
    const cleanCode=(value:any)=>String(value??"").normalize("NFKC").replace(/[\u200B-\u200D\u2060\uFEFF]/g,"").replace(/[\u0000-\u001F\u007F]/g,"").trim();
    const raw=cleanCode(code);
    if(!raw||scanLookupBusyRef.current)return;
    scanLookupBusyRef.current=true;
    setScanError("");
    try{
      const candidates:string[]=[raw];
      const add=(value:any)=>{const cleaned=cleanCode(value);if(cleaned&&!candidates.includes(cleaned))candidates.push(cleaned);};
      // QR labels from both SOPHAL GMAO and the legacy Engineering application are supported.
      try{const decoded=cleanCode(decodeURIComponent(raw));if(decoded&&decoded!==raw)add(decoded);}catch{}
      const decodedRaw=candidates[candidates.length-1];
      const equipmentPrefix=decodedRaw.match(/^(?:SOPHAL|ENGINEERING)[-_ ]?(?:EQ|EQUIPMENT)\s*[:#|/-]\s*(.+)$/i);
      if(equipmentPrefix)add(equipmentPrefix[1]);
      try{
        const parsed=new URL(decodedRaw,window.location.origin);
        for(const key of ["sku","id","equipment","equipment_id","equipmentId","equipment_uuid","equipmentUuid","source_equipment_uuid","sourceEquipmentUuid","equipment_tag","equipmentTag","legacy_id","legacyId","engineering_legacy_id","product","product_id","productId","part","part_number","partNumber","barcode","manufacturer_reference","manufacturerReference","reference"])
          add(parsed.searchParams.get(key));
        const last=parsed.pathname.split("/").filter(Boolean).pop()||"";
        if(last){try{add(decodeURIComponent(last));}catch{add(last);}}
      }catch{}
      try{
        const parsed=JSON.parse(decodedRaw);
        for(const key of ["sku","barcode","part_number","partNumber","manufacturer_reference","manufacturerReference","alternative_part_number","product_id","productId","equipment_id","equipmentId","equipment_uuid","equipmentUuid","source_equipment_uuid","sourceEquipmentUuid","equipment_tag","equipmentTag","legacy_id","legacyId","engineering_legacy_id","equipment","id","reference"])
          add(parsed?.[key]);
      }catch{}
      // Some legacy QR labels contain only a UUID or numeric Engineering record ID.
      const normalized=[...new Set(candidates.map(cleanCode).filter(Boolean))];
      const normalizeCode=(value:any)=>cleanCode(value).toLocaleLowerCase().replace(/[\s\u00A0]+/g,"");
      const equipmentFields=["id","equipment_tag","serial_number","source_equipment_uuid","engineering_legacy_id"];
      let equipmentMatch=equipmentRows.find((e:any)=>equipmentFields.some(field=>{
        const value=e?.[field];
        return value!=null&&normalized.some(candidate=>normalizeCode(candidate)===normalizeCode(value));
      }));
      if(!equipmentMatch&&supabase){
        const selectEquipment="id,equipment_tag,name,serial_number,manufacturer,model,location,site_id,unit_id,service_id,status,source_equipment_uuid,engineering_legacy_id";
        const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
        for(const candidate of normalized){
          let found:any=null;
          if(uuid.test(candidate)){
            for(const field of ["id","source_equipment_uuid"]){
              const result=await supabase.from("org_equipment").select(selectEquipment).eq("company_id",props.companyId).eq(field,candidate).limit(1).maybeSingle();
              if(result.error)throw result.error;
              if(result.data){found=result.data;break;}
            }
          }
          if(!found){
            for(const field of ["equipment_tag","serial_number"]){
              const result=await supabase.from("org_equipment").select(selectEquipment).eq("company_id",props.companyId).ilike(field,candidate).limit(1).maybeSingle();
              if(result.error)throw result.error;
              if(result.data){found=result.data;break;}
            }
          }
          if(!found&&/^\d+$/.test(candidate)){
            const result=await supabase.from("org_equipment").select(selectEquipment).eq("company_id",props.companyId).eq("engineering_legacy_id",Number(candidate)).limit(1).maybeSingle();
            if(result.error)throw result.error;
            if(result.data)found=result.data;
          }
          if(found){equipmentMatch=found;break;}
        }
      }
      if(equipmentMatch){
        setSelectedEquipmentId(equipmentMatch.id);setRequestEquipmentId(equipmentMatch.id);
        setMobileView("equipment");setScanError("");stopScanner();return;
      }
      let productMatch=products.find((p:any)=>["id","sku","barcode","part_number","manufacturer_reference","alternative_part_number"].some(field=>{
        const value=p?.[field];return value!=null&&normalized.some(candidate=>normalizeCode(candidate)===normalizeCode(value));
      }));
      if(!productMatch&&supabase){
        for(const candidate of normalized){
          // Part references are stored in spare_part_details, not necessarily in products.barcode.
          for(const field of ["part_number","manufacturer_reference","alternative_part_number"]){
            const detail=await supabase.from("spare_part_details").select("product_id").eq("company_id",props.companyId).ilike(field,candidate).not("product_id","is",null).limit(1).maybeSingle();
            if(detail.error)throw detail.error;
            if(detail.data?.product_id){
              const product=await supabase.from("products").select("id,sku,name,barcode").eq("company_id",props.companyId).eq("id",detail.data.product_id).limit(1).maybeSingle();
              if(product.error)throw product.error;
              if(product.data){productMatch=product.data;break;}
            }
          }
          if(productMatch)break;
          for(const field of ["sku","barcode"]){
            const product=await supabase.from("products").select("id,sku,name,barcode").eq("company_id",props.companyId).ilike(field,candidate).limit(1).maybeSingle();
            if(product.error)throw product.error;
            if(product.data){productMatch=product.data;break;}
          }
          if(productMatch)break;
        }
      }
      if(productMatch){setSelectedProductId(productMatch.id);setMobileView("home");setScanError("");stopScanner();setScanKey(v=>v+1);return;}
      setScanError(t.notFound+" — Code lu : "+raw.slice(0,100));
    }catch(error:any){
      setScanError((error?.message||t.notFound)+" — Code lu : "+raw.slice(0,100));
      console.error("SOPHAL QR lookup failed",{error,raw,normalizedCompanyId:props.companyId,equipmentRows:equipmentRows.length});
    }finally{scanLookupBusyRef.current=false;}
  };
  const startScanner=()=>{if(scanOpenRef.current)return;scanLookupBusyRef.current=false;props.onClearScanContext?.();setMobileView("scanner");scanOpenRef.current=true;setSelectedEquipmentId(null);setRequestEquipmentId(null);setSelectedProductId(null);setScanError("");setScanValue("");setCameraReady(false);setCameraStarting(false);setScanKey(v=>v+1);setScanOpen(true);};
  const closeEquipmentDetail=()=>{setMobileView("home");setSelectedEquipmentId(null);setRequestEquipmentId(null);props.onClearScanContext?.();};
  const rescan=()=>{
    scanLookupBusyRef.current=false;
    // A decoded equipment QR has already closed the scanner and released its
    // camera stream. Re-open it directly instead of closing it a second time
    // and racing the scanner effect during a delayed remount.
    initialEquipmentAppliedRef.current=true;
    setMobileView("scanner");
    setSelectedEquipmentId(null);
    setRequestEquipmentId(null);
    setSelectedProductId(null);
    props.onClearScanContext?.();
    setScanError("");
    setScanValue("");
    setCameraReady(false);
    setCameraStarting(false);
    cameraSessionRef.current++;
    cameraStartingRef.current=false;
    if(nativeScanFrameRef.current!==null)window.cancelAnimationFrame(nativeScanFrameRef.current);
    nativeScanFrameRef.current=null;
    scannerControlsRef.current?.stop();scannerControlsRef.current=null;
    try{(zxingRef.current as any)?.reset();}catch(error){console.warn("Scanner reset failed",error);}
    zxingRef.current=null;
    const video=videoRef.current;
    const activeStream=streamRef.current || (video?.srcObject instanceof MediaStream ? video.srcObject : null);
    activeStream?.getTracks().forEach(track=>{try{track.stop();}catch{}});
    streamRef.current=null;
    if(video){try{video.pause();}catch{};video.srcObject=null;video.removeAttribute("src");}
    scanOpenRef.current=true;
    setScanKey(v=>v+1);
    setScanOpen(true);
  };
  const matches=products.filter((p:any)=>!manualSearch||[p.sku,p.name,p.barcode,p.part_number].some((v:any)=>String(v||"").toLowerCase().includes(manualSearch.toLowerCase()))).slice(0,8);
  const equipmentMatches=equipmentRows.filter((e:any)=>!manualSearch||[e.equipment_tag,e.name,e.model,e.serial_number].some((v:any)=>String(v||"").toLowerCase().includes(manualSearch.toLowerCase()))).slice(0,8);
  const metrics=useMemo(()=>({parts:products.filter((p:any)=>p.is_active!==false).length,stores:warehouses.filter((w:any)=>w.is_active!==false).length}),[products,warehouses]);
  return <div className="mwa" dir={ar?"rtl":"ltr"}>
    <section className="mwa-hero">
      <div className="mwa-hero-copy"><span className="mwa-eyebrow"><Smartphone size={14}/>{t.eyebrow}</span><h2>{t.title}</h2><p>{t.sub}</p></div>
      <div className="mwa-hero-icon"><Warehouse size={42}/></div>
    </section>
    <section className="mwa-metrics">
      <article><span className="mwa-metric-icon"><PackageCheck size={18}/></span><div><strong>{metrics.parts}</strong><small>{t.parts}</small></div></article>
      <article><span className="mwa-metric-icon"><Warehouse size={18}/></span><div><strong>{metrics.stores}</strong><small>{t.stores}</small></div></article>
      <article><span className="mwa-metric-icon"><ClipboardList size={18}/></span><div><strong>{access?.canCreate?"✓":"—"}</strong><small>{t.access}</small></div></article>
    </section>
    <section className="mwa-mini-dashboard">
      <div className="mwa-mini-dashboard-head"><span><Activity size={16}/> {ar?"ملخص سريع":en?"Quick overview":"Vue rapide technicien"}</span><small>{equipmentLoading?(ar?"تحميل…":en?"Loading…":"Chargement…"):(ar?"محدّث":en?"Live summary":"Synthèse disponible")}</small></div>
      <div className="mwa-mini-kpis"><article><b>{equipmentRows.length}</b><small>{ar?"المعدات":en?"Equipment":"Équipements"}</small></article><article><b>{metrics.parts}</b><small>{ar?"قطع الغيار":en?"Spare parts":"Références pièces"}</small></article><article><b>{metrics.stores}</b><small>{ar?"المخازن":en?"Stores":"Magasins"}</small></article></div>
      <p>{ar?"الوصول المباشر للمهام الأساسية فقط.":en?"Direct access to essential field tasks only.":"Accès direct aux opérations essentielles, sans navigation dans les autres modules."}</p>
    </section>
    <section className="mwa-action-center">
      <div className="mwa-section-title"><ClipboardCheck size={18}/><h3>{ar?"مهامي السريعة":en?"My quick actions":"Actions rapides technicien"}</h3></div>
      <div className="mwa-action-grid">
        <button type="button" onClick={()=>setActiveAction("breakdowns")}><AlertTriangle/><span>{ar?"تصريح عطل / أمر عمل":en?"Report breakdown / WO":"Déclarer une panne / OT"}</span></button>
        <button type="button" onClick={()=>setActiveAction("pm")}><CalendarDays/><span>{ar?"الصيانة الوقائية":en?"Preventive maintenance":"Maintenance préventive"}</span></button>
        <button type="button" onClick={()=>setActiveAction("operating")}><Gauge/><span>{ar?"وقت التشغيل":en?"Operating time":"Operating Time"}</span></button>
        <button type="button" onClick={()=>setActiveAction("requests")}><ClipboardCheck/><span>{ar?"طلب قطع الغيار":en?"Spare-part request":"Demande magasin"}</span></button>
        <button type="button" onClick={()=>setActiveAction("equipment")}><Wrench/><span>{ar?"ملف المعدة":en?"Equipment dossier":"Fiche équipement"}</span></button>
        <button type="button" onClick={()=>setActiveAction("breakdownList")}><ClipboardList/><span>{ar?"سجل التدخلات":en?"Intervention history":"Historique interventions"}</span></button>
        <button type="button" onClick={()=>setActiveAction("parts")}><PackageCheck/><span>{ar?"القطع التقنية":en?"Technical parts":"Pièces techniques"}</span></button>
        <button type="button" onClick={()=>setActiveAction("sop")}><ShieldCheck/><span>{ar?"إجراءات SOP":en?"SOP procedures":"SOP & procédures"}</span></button>
        <button type="button" onClick={()=>setActiveAction("stats")}><BarChart3/><span>{ar?"مؤشرات الصيانة":en?"Maintenance KPIs":"KPI maintenance"}</span></button>
        <button type="button" onClick={()=>setActiveAction("dashboard")}><Activity/><span>{ar?"ملخص الهندسة":en?"Engineering overview":"Synthèse Engineering"}</span></button>
      </div>
    </section>
    {activeAction&&<ModalPortal><div className="mwa-action-backdrop" onClick={()=>setActiveAction(null)}><section className="mwa-action-modal" role="dialog" aria-modal="true" onClick={e=>e.stopPropagation()}>
      <header><div><small>{lang==="ar"?"مساعد GMAO للهاتف":lang==="en"?"MOBILE GMAO ASSISTANT":"ASSISTANT GMAO MOBILE"}</small><b>{({breakdowns:lang==="ar"?"تصريح عطل / أمر عمل":lang==="en"?"Report breakdown / Work order":"Déclaration panne / Ordre de travail",pm:lang==="ar"?"الصيانة الوقائية":lang==="en"?"Preventive maintenance":"Maintenance préventive",operating:lang==="ar"?"وقت التشغيل":lang==="en"?"Operating time":"Temps de fonctionnement",requests:lang==="ar"?"طلب قطع الغيار":lang==="en"?"Spare-part request":"Demande magasin",equipment:lang==="ar"?"ملف المعدات":lang==="en"?"Equipment register":"Parc équipements",breakdownList:lang==="ar"?"سجل التدخلات":lang==="en"?"Intervention history":"Historique des interventions",parts:lang==="ar"?"القطع التقنية":lang==="en"?"Technical parts":"Pièces techniques",sop:lang==="ar"?"الإجراءات وتعليمات SOP":lang==="en"?"SOP & procedures":"SOP & procédures",stats:lang==="ar"?"مؤشرات الصيانة":lang==="en"?"Maintenance KPIs":"KPI maintenance",dashboard:lang==="ar"?"ملخص الهندسة":lang==="en"?"Engineering overview":"Synthèse Engineering"} as const)[activeAction]}</b></div><button type="button" aria-label={lang==="ar"?"إغلاق":lang==="en"?"Close":"Fermer"} title={lang==="ar"?"إغلاق":lang==="en"?"Close":"Fermer"} onClick={()=>setActiveAction(null)}><X size={20}/></button></header>
      <div className="mwa-action-modal-body">
        {activeAction==="requests"?<SpareParts {...props} view="requests" initialEquipmentId={requestEquipmentId||selectedEquipmentId} initialProductId={selectedProductId} onSaved={async()=>{await props.onSaved();}}/>:
          <EngineeringApp companyId={props.companyId} theme={props.theme||"light"} stockLang={lang} embedded hideNavigation initialTab={activeAction} sharedUser={null} stockWarehouses={warehouses} stockCategories={props.categories} myScopes={props.myScopes||[]} currentRole={props.role} requestAccess={access} moduleAccess={{canView:!!access?.canView,canCreate:!!access?.canCreate,canEdit:!!access?.canEdit,canDelete:!!access?.canDelete}} initialEquipmentId={selectedEquipmentId||requestEquipmentId}/>}
      </div>
    </section></div></ModalPortal>}
    <section className="mwa-quick-actions"><button type="button" className="mwa-scan-btn" onClick={()=>void startScanner()}><Camera size={19}/><span>{t.scan}</span></button><label className="mwa-manual-search"><Search size={18}/><input value={manualSearch} onChange={e=>setManualSearch(e.target.value)} placeholder={ar?"ابحث عن قطعة أو معدة / الرمز":en?"Search part or equipment tag":"Rechercher une pièce ou un équipement / tag"}/></label></section>
    {manualSearch&&<section className="mwa-search-results">{equipmentMatches.map((e:any)=><button type="button" key={"eq-"+e.id} onClick={()=>{setSelectedEquipmentId(e.id);setMobileView("equipment");setManualSearch("");}}><span><b>{e.equipment_tag}</b><small>{e.name} · {e.model||"—"}</small></span><Wrench size={17}/></button>)}{matches.map((p:any)=><button type="button" key={p.id} onClick={()=>{setSelectedProductId(p.id);setManualSearch("");setScanKey(v=>v+1);}}><span><b>{p.sku||"—"}</b><small>{p.name}</small></span><CheckCircle2 size={17}/></button>)}{!matches.length&&!equipmentMatches.length&&<p>{t.notFound}</p>}</section>}
    <section className="mwa-equipment-summary"><div className="mwa-section-title"><Wrench size={18}/><h3>{ar?"المعدات":en?"Equipment":"Équipements"}</h3><span>{equipmentRows.length}</span></div>{equipmentLoading?<p className="mwa-muted">{ar?"جارٍ تحميل المعدات…":en?"Loading equipment…":"Chargement des équipements…"}</p>:equipmentLoadError?<p className="mwa-error">{equipmentLoadError}</p>:equipmentRows.length?<div className="mwa-equipment-list">{equipmentRows.slice(0,6).map((e:any)=><button type="button" className="mwa-equipment-card" key={e.id} onClick={()=>{setSelectedEquipmentId(e.id);setMobileView("equipment");}}><span className="mwa-equipment-icon"><Wrench size={18}/></span><span className="mwa-equipment-copy"><b>{e.name}</b><small className="mwa-equipment-tag">{e.equipment_tag||"—"}</small><small className="mwa-equipment-unit">{unitNames[e.unit_id]||"Unité non renseignée"}</small></span><ChevronRight size={17}/></button>)}{equipmentRows.length>6&&<small className="mwa-muted">{ar?"استخدم البحث للعثور على باقي المعدات":en?"Use search to find the remaining equipment":"Utilisez la recherche pour retrouver les autres équipements."}</small>}</div>:<p className="mwa-muted">{ar?"لا توجد معدات متاحة":en?"No equipment available":"Aucun équipement accessible."}</p>}</section>
    {mobileView==="equipment"&&selectedEquipmentId&&<ModalPortal><div className="mwa-equipment-detail-backdrop" onClick={closeEquipmentDetail}><section className="mwa-equipment-detail-modal" role="dialog" aria-modal="true" onClick={e=>e.stopPropagation()}><div className="mwa-equipment-detail-head"><b>{ar?"ملف المعدة":en?"Equipment dossier":"Fiche équipement"}</b><div className="mwa-equipment-detail-actions"><button type="button" className="mwa-equipment-rescan" onClick={e=>{e.preventDefault();e.stopPropagation();rescan();}}><RotateCw size={16}/>{ar?"إعادة المسح":en?"Scan again":"Scanner à nouveau"}</button><button type="button" className="mwa-equipment-detail-close" onClick={closeEquipmentDetail} aria-label={t.close}><X size={20}/></button></div></div>{props.canReportBreakdown&&props.onReportBreakdown&&<button type="button" className="mwa-create-wo-btn" onClick={()=>{props.onReportBreakdown?.(selectedEquipmentId);setMobileView("home");setSelectedEquipmentId(null);setRequestEquipmentId(null);}}><ClipboardList size={18}/><span>{ar?"تسجيل عطل وإنشاء أمر عمل":en?"Report a breakdown / Create work order":"Saisir une panne / Créer un OT"}</span><small>{equipmentRows.find((row:any)=>row.id===selectedEquipmentId)?.equipment_tag||""}</small></button>}<EquipmentManagement companyId={props.companyId} lang={lang} myScopes={props.myScopes||[]} equipmentSeed={selectedEquipmentId} access={{isAdmin:!!access?.isAdmin,canCreate:props.canManageEquipmentParts===true,canDelete:props.canDeleteEquipmentParts===true}} canRequestParts={props.canRequestParts===true} canReportBreakdown={props.canReportBreakdown===true} onReportBreakdown={props.onReportBreakdown} onBackToList={closeEquipmentDetail} onRequestParts={id=>{setMobileView("home");setRequestEquipmentId(id);setSelectedEquipmentId(null);setScanKey(v=>v+1);}}/></section></div></ModalPortal>}
    {requestEquipmentId&&<div className="mwa-selected mwa-selected-equipment"><Wrench size={17}/>{ar?"طلب قطعة للمعدة":en?"Spare-part request for":"Demande de pièce pour"} {equipmentRows.find((e:any)=>e.id===requestEquipmentId)?.name||"—"}<button type="button" onClick={()=>setRequestEquipmentId(null)}><X size={16}/></button></div>}
    {selectedProductId&&<div className="mwa-selected"><CheckCircle2 size={17}/>{t.selected}: {products.find((p:any)=>p.id===selectedProductId)?.name||"—"}<button type="button" className="mwa-product-rescan" onClick={rescan}><RotateCw size={15}/>{ar?"إعادة المسح":en?"Scan again":"Scanner à nouveau"}</button><button type="button" aria-label={t.close} onClick={()=>setSelectedProductId(null)}><X size={16}/></button></div>}
    {mobileView==="scanner"&&scanOpen&&<ModalPortal><div className="mwa-scanner-backdrop" onClick={stopScanner}><section className="mwa-scanner" role="dialog" aria-modal="true" onClick={e=>e.stopPropagation()}><header><b>{t.scan}</b><button type="button" className="icon-btn mwa-scanner-close" aria-label={t.close} title={t.close} onClick={e=>{e.preventDefault();e.stopPropagation();setMobileView("home");stopScanner();}}><X size={20}/></button></header><div className="mwa-video-stage"><video key={scanKey} ref={videoRef} playsInline muted autoPlay/><div className="mwa-camera-start" hidden={cameraReady}><Camera size={34}/><b>{cameraStarting?"Ouverture de la caméra…":"Activer la caméra"}</b><button type="button" disabled={cameraStarting} onClick={()=>void activateCamera()}>{cameraStarting?"Patientez…":"Autoriser et ouvrir la caméra"}</button></div></div><p role="status">{scanError|| (cameraReady?"Scannez le QR d’un équipement ou le code-barres d’une pièce.":"Appuyez sur le bouton pour autoriser l’accès à la caméra.")}</p><label><Search size={16}/><input value={scanValue} onChange={e=>setScanValue(e.target.value)} placeholder={t.searchPlaceholder}/><button type="button" onClick={()=>void selectScannedCode(scanValue)}>{t.choose}</button></label><div className="mwa-scanner-actions"><button type="button" className="secondary-btn" onClick={e=>{e.preventDefault();e.stopPropagation();stopScanner();}}><X size={16}/>{t.close}</button></div></section></div></ModalPortal>}
    <section className="mwa-flow">
      <div className="mwa-section-title"><Activity size={17}/><h3>{t.flow}</h3></div>
      <div className="mwa-steps"><div><b>01</b><span>{t.step1}</span></div><i/><div><b>02</b><span>{t.step2}</span></div><i/><div><b>03</b><span>{t.step3}</span></div></div>
      <p className="mwa-stock-note">{t.hint}</p>
    </section>
    <section className="mwa-request-area">
      <div className="mwa-section-title"><ClipboardList size={18}/><h3>{t.requests}</h3></div>
      <SpareParts key={scanKey+"-"+(requestEquipmentId||"")} {...props} view="requests" initialEquipmentId={requestEquipmentId} initialProductId={selectedProductId}/>
    </section>
  </div>;
}
