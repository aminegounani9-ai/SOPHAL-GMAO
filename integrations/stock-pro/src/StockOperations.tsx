import { useCallback, useEffect, useState } from "react";
import ModalPortal from "./ModalPortal";
import type { FormEvent } from "react";
import { Plus, Trash2, BarChart3, Pencil, X } from "lucide-react";
import { supabase } from "./lib/supabase";
import { fetchAllRows } from "./lib/fetchAllRows";

type Line = { product_id: string; quantity: string; unit_price: string };
type Props = {
  page: "categories" | "transfers" | "inventory" | "locations" | "reports";
  companyId: string;
  defaultWarehouseId?:string;
  products: any[];
  categories:any[];
  warehouses: any[];
  role: string;
  access?: {isAdmin:boolean;canView:boolean;canCreate:boolean;canEdit:boolean;canDelete:boolean;canApprove:boolean;canIssue:boolean;canReceive:boolean;canTransfer:boolean;canInventory:boolean};
  money: (value: number) => string;
  lang: "fr" | "en" | "ar";
  onSaved: () => Promise<void>;
};
const words = {
  fr: { edit:"Modifier",newRecord:"Nouvel enregistrement",comparison:"Comparatif des opérations",capacityUnit:"Unité de capacité",root:"Racine",validation:"Validation",records:"enregistrement(s)",add:"Nouveau", save:"Enregistrer", cancel:"Annuler", empty:"Aucun enregistrement", product:"Article", qty:"Quantité", price:"Prix unitaire", source:"Entrepôt source", dest:"Entrepôt destination", warehouse:"Entrepôt", location:"Emplacement", locationCode:"Code emplacement", locationType:"Type emplacement", parent:"Emplacement parent", lot:"N° de lot", manufacture:"Date fabrication", expiry:"Date péremption", onHand:"Quantité disponible", capacity:"Capacité", number:"N° document", note:"Notes", date:"Date", status:"Statut", category:"Catégorie", name:"Nom", desc:"Description", amount:"Montant", method:"Mode de paiement", type:"Type de retour", customer:"Client", supplier:"Fournisseur", reason:"Motif", count:"Quantité comptée", expected:"Théorique", diff:"Écart", action:"Action", addLine:"Ajouter une ligne", transfer:"Transfert", inventory:"Inventaire", customerReturn:"Retour client", supplierReturn:"Retour fournisseur", expense:"Dépense", total:"Total", products:"Articles", stockValue:"Valeur du stock (achat)", low:"Articles sous seuil", sales:"Ventes", purchases:"Achats", expenses:"Dépenses", margin:"Marge brute estimée", period:"Période", from:"Du", to:"Au", noStock:"Stock nul", reportHint:"Suivi des niveaux de stock et des mouvements de pièces.", references:"Références actives", totalQty:"Quantité totale", movements:"Mouvements", transfers:"Transferts", inbound:"Entrées", outbound:"Sorties", adjustments:"Ajustements", reports:"Rapports & analyses", payments:"Paiements & règlements", transactionType:"Type de règlement", linkedDocument:"Document lié", reference:"Référence", cash:"Espèces", bankTransfer:"Virement bancaire", card:"Carte", cheque:"Chèque", other:"Autre", customerReceipt:"Encaissement client", supplierPayment:"Paiement fournisseur", categoryName:"Nom de la catégorie", choose:"Sélectionner", loading:"Chargement..." },
  en: { edit:"Edit",newRecord:"New record",comparison:"Operations comparison",capacityUnit:"Capacity unit",root:"Root",validation:"Approval",records:"record(s)",add:"New", save:"Save", cancel:"Cancel", empty:"No records", product:"Product", qty:"Quantity", price:"Unit price", source:"Source warehouse", dest:"Destination warehouse", warehouse:"Warehouse", location:"Location", locationCode:"Location code", locationType:"Location type", parent:"Parent location", lot:"Lot number", manufacture:"Manufacturing date", expiry:"Expiry date", onHand:"Available quantity", capacity:"Capacity", number:"Document no.", note:"Notes", date:"Date", status:"Status", category:"Category", name:"Name", desc:"Description", amount:"Amount", method:"Payment method", type:"Return type", customer:"Customer", supplier:"Supplier", reason:"Reason", count:"Counted quantity", expected:"Expected", diff:"Difference", action:"Action", addLine:"Add line", transfer:"Transfer", inventory:"Stock count", customerReturn:"Customer return", supplierReturn:"Supplier return", expense:"Expense", total:"Total", products:"Products", stockValue:"Stock value (cost)", low:"Low stock items", sales:"Sales", purchases:"Purchases", expenses:"Expenses", margin:"Estimated gross margin", period:"Period", from:"From", to:"To", noStock:"Out of stock", reportHint:"Spare-part stock levels and movements overview.", references:"Active references", totalQty:"Total quantity", movements:"Movements", transfers:"Transfers", inbound:"Inbound", outbound:"Outbound", adjustments:"Adjustments", reports:"Reports & analytics", payments:"Payments & settlements", transactionType:"Transaction type", linkedDocument:"Linked document", reference:"Reference", cash:"Cash", bankTransfer:"Bank transfer", card:"Card", cheque:"Cheque", other:"Other", customerReceipt:"Customer receipt", supplierPayment:"Supplier payment", categoryName:"Category name", choose:"Select", loading:"Loading..." },
  ar: { edit:"تعديل",newRecord:"تسجيل جديد",comparison:"مقارنة العمليات",capacityUnit:"وحدة السعة",root:"الجذر",validation:"المصادقة",records:"سجل",add:"جديد", save:"حفظ", cancel:"إلغاء", empty:"لا توجد سجلات", product:"المنتج", qty:"الكمية", price:"سعر الوحدة", source:"المخزن المصدر", dest:"المخزن الوجهة", warehouse:"المخزن", location:"الموقع", locationCode:"رمز الموقع", locationType:"نوع الموقع", parent:"الموقع الأب", lot:"رقم الدفعة", manufacture:"تاريخ التصنيع", expiry:"تاريخ الصلاحية", onHand:"الكمية المتاحة", capacity:"السعة", number:"رقم الوثيقة", note:"ملاحظات", date:"التاريخ", status:"الحالة", category:"الفئة", name:"الاسم", desc:"الوصف", amount:"المبلغ", method:"طريقة الدفع", type:"نوع الإرجاع", customer:"العميل", supplier:"المورد", reason:"السبب", count:"الكمية الفعلية", expected:"النظري", diff:"الفرق", action:"إجراء", addLine:"إضافة سطر", transfer:"تحويل", inventory:"جرد المخزون", customerReturn:"إرجاع من عميل", supplierReturn:"إرجاع إلى مورد", expense:"مصروف", total:"الإجمالي", products:"المنتجات", stockValue:"قيمة المخزون (شراء)", low:"منتجات تحت الحد", sales:"المبيعات", purchases:"المشتريات", expenses:"المصاريف", margin:"الهامش الإجمالي التقديري", period:"الفترة", from:"من", to:"إلى", noStock:"نفد المخزون", reportHint:"متابعة مستويات المخزون وحركات قطع الغيار.", references:"الأصناف النشطة", totalQty:"إجمالي الكمية", movements:"الحركات", transfers:"التحويلات", inbound:"الوارد", outbound:"الصادر", adjustments:"التسويات", reports:"التقارير والتحليلات", payments:"المدفوعات والتسويات", transactionType:"نوع العملية", linkedDocument:"الوثيقة المرتبطة", reference:"المرجع", cash:"نقداً", bankTransfer:"تحويل بنكي", card:"بطاقة", cheque:"صك", other:"أخرى", customerReceipt:"تحصيل من عميل", supplierPayment:"دفع لمورد", categoryName:"اسم الفئة", choose:"اختر", loading:"جار التحميل..." }
};
export default function StockOperations({page,companyId,defaultWarehouseId:assignedWarehouseId="",products,categories,warehouses,role,access,money,lang,onSaved}:Props) {
  const t=words[lang]; const rtl=lang==="ar"; const tx=(fr:string,en:string,ar:string)=>lang==="ar"?ar:lang==="en"?en:fr; const defaultWarehouseId=assignedWarehouseId||(warehouses.length===1?warehouses[0].id:""); const categoryName=(id:string|null|undefined)=>categories.find((x:any)=>x.id===id)?.name||tx("Sans catégorie","Uncategorized","بدون فئة");
  const canApprove=access?access.isAdmin||access.canApprove:["owner","admin","director","manager"].includes(role);
  const canTransfer=access?access.isAdmin||access.canTransfer:["owner","admin","director","manager","warehouse"].includes(role);
  const canReceive=access?access.isAdmin||access.canReceive:["owner","admin","director","manager","warehouse"].includes(role);
  const fallbackWriteRole=["owner","admin","director","manager"].includes(role);
  const canCreateRecord=access?(access.isAdmin||(page==="transfers"?access.canTransfer:page==="inventory"?access.canInventory:["categories","locations"].includes(page)&&access.canCreate)):fallbackWriteRole||(role==="warehouse"&&["transfers","inventory","locations"].includes(page));
  const canEditRecord=access?(access.isAdmin&&["categories","locations"].includes(page)||["categories","locations"].includes(page)&&access.canEdit):fallbackWriteRole||(role==="warehouse"&&page==="locations");
  const canDeleteRecord=access?access.isAdmin||access.canDelete:fallbackWriteRole;
  const canRowActions=canEditRecord||canDeleteRecord;
  const [rows,setRows]=useState<any[]>([]); const [busy,setBusy]=useState(false); const [loading,setLoading]=useState(true);
  const [form,setForm]=useState<Record<string,string>>({}); const [editingId,setEditingId]=useState<string|null>(null); const [formOpen,setFormOpen]=useState(false); const [lines,setLines]=useState<Line[]>([{product_id:"",quantity:"",unit_price:""}]);
  const canWrite=editingId?canEditRecord:canCreateRecord;
  const localDateString=(date:Date)=>{const pad=(n:number)=>String(n).padStart(2,"0");return date.getFullYear()+"-"+pad(date.getMonth()+1)+"-"+pad(date.getDate());};
  const [start,setStart]=useState(()=>{const now=new Date();return localDateString(new Date(now.getFullYear(),now.getMonth(),1));});
  const [end,setEnd]=useState(()=>localDateString(new Date()));
  const [report,setReport]=useState<any>({balances:[],movements:[],transfers:[]});
  const locationTypeLabel=(s:string)=>({zone:lang==="ar"?"منطقة":lang==="en"?"Zone":"Zone",aisle:lang==="ar"?"ممر":lang==="en"?"Aisle":"Allée",rack:lang==="ar"?"رفوف":lang==="en"?"Rack":"Rack",shelf:lang==="ar"?"رف":lang==="en"?"Shelf":"Étagère",bin:lang==="ar"?"صندوق":lang==="en"?"Bin":"Bac / Case",receiving:lang==="ar"?"استلام":lang==="en"?"Receiving":"Réception",shipping:lang==="ar"?"شحن":lang==="en"?"Shipping":"Expédition",quarantine:lang==="ar"?"حجر":lang==="en"?"Quarantine":"Quarantaine",returns:lang==="ar"?"مرتجعات":lang==="en"?"Returns":"Retours"} as Record<string,string>)[s]||s;
  const label = page==="locations"?(lang==="ar"?"مواقع التخزين":lang==="en"?"Storage locations":"Emplacements de stockage"):page==="transfers"?t.transfer:page==="inventory"?t.inventory:page==="categories"?t.category:t.reports;
  const load=useCallback(async()=>{
    if(!supabase)return;setLoading(true);
    try {
      const warehouseIds=(warehouses||[]).map((w:any)=>w.id).filter(Boolean);
      const empty:any={data:[],error:null};
      const transferScope=(query:any)=>warehouseIds.length?query.or("source_warehouse_id.in.("+warehouseIds.join(",")+"),destination_warehouse_id.in.("+warehouseIds.join(",")+")"):query.eq("id","00000000-0000-0000-0000-000000000000");
      if(page==="locations"){
        const r=warehouseIds.length?await supabase!.from("storage_locations").select("*, warehouses(name)").eq("company_id",companyId).in("warehouse_id",warehouseIds).order("warehouse_id").order("code"):empty;
        if(r.error)throw r.error;const locationData=r.data??[];const parentNames=new Map(locationData.map((x:any)=>[x.id,x.name]));setRows(locationData.map((x:any)=>({...x,parent:{name:parentNames.get(x.parent_id)||null}})));
      } else if(page==="categories"){
        const r=await fetchAllRows(()=>supabase!.from("product_categories").select("*").eq("company_id",companyId).order("name"));if(r.error)throw r.error;setRows(r.data??[]);
      } else if(page==="transfers"){
        const r=warehouseIds.length?await fetchAllRows(()=>transferScope(supabase!.from("stock_transfers").select("*, source:warehouses!stock_transfers_source_warehouse_id_fkey(name), destination:warehouses!stock_transfers_destination_warehouse_id_fkey(name), stock_transfer_items(id,product_id,quantity,received_quantity,products:products!stock_transfer_items_company_product_fk(name,sku))").eq("company_id",companyId)).order("created_at",{ascending:false})):empty;
        if(r.error)throw r.error;setRows(r.data??[]);
      } else if(page==="inventory"){
        const r=warehouseIds.length?await fetchAllRows(()=>supabase!.from("inventory_counts").select("*, warehouses(name), inventory_count_items!inventory_count_items_company_count_fk(count_id,product_id,expected_quantity,counted_quantity,difference,products:products!inventory_count_items_company_product_fk(name,sku))").eq("company_id",companyId).in("warehouse_id",warehouseIds).order("created_at",{ascending:false})):empty;
        if(r.error)throw r.error;setRows(r.data??[]);
      } else {
        const [b,m,tr]=warehouseIds.length?await Promise.all([
          fetchAllRows(()=>supabase!.from("stock_balances").select("product_id,warehouse_id,quantity_on_hand").eq("company_id",companyId).in("warehouse_id",warehouseIds)),
          fetchAllRows(()=>supabase!.from("stock_movements").select("movement_type,quantity,created_at").eq("company_id",companyId).in("warehouse_id",warehouseIds).gte("created_at",new Date(start+"T00:00:00").toISOString()).lt("created_at",(()=>{const exclusiveEnd=new Date(end+"T00:00:00");exclusiveEnd.setDate(exclusiveEnd.getDate()+1);return exclusiveEnd.toISOString();})()).order("created_at",{ascending:false})),
          fetchAllRows(()=>transferScope(supabase!.from("stock_transfers").select("status").eq("company_id",companyId)).gte("transfer_date",start).lte("transfer_date",end))
        ]):[empty,empty,empty];
        for(const x of [b,m,tr])if(x.error)throw x.error;setReport({balances:b.data??[],movements:m.data??[],transfers:tr.data??[]});
      }
    } catch(e:any){window.alert(e.message)} finally{setLoading(false)}
  },[page,companyId,start,end,warehouses,role]);
  useEffect(()=>{void load()},[load]);
  const addLine=()=>setLines(v=>[...v,{product_id:"",quantity:"",unit_price:""}]);
  async function deleteDraft(row:any){if(!supabase||(!access?.canDelete&&!access?.isAdmin))return;const allowed=(page==="transfers"||page==="inventory")&&row.status==="draft";if(!allowed&&page!=="categories"&&page!=="locations")return;const label=page==="categories"?"cette catégorie":page==="locations"?"cet emplacement":page==="transfers"?"ce transfert brouillon":"cet inventaire brouillon";if(!window.confirm(tx("Supprimer ","Delete ","حذف ")+label+tx(" ? Cette action est irréversible.","? This action cannot be undone.","؟ هذا الإجراء لا يمكن التراجع عنه.")))return;setBusy(true);try{let result:any;if(page==="categories")result=await supabase!.from("product_categories").delete().eq("id",row.id).eq("company_id",companyId);else if(page==="locations")result=await supabase!.from("storage_locations").update({is_active:false}).eq("id",row.id).eq("company_id",companyId);else if(page==="transfers")result=await supabase!.from("stock_transfers").delete().eq("id",row.id).eq("company_id",companyId).eq("status","draft");else result=await supabase!.from("inventory_counts").delete().eq("id",row.id).eq("company_id",companyId).eq("status","draft");if(result.error)throw result.error;setEditingId(null);reset();await load();await onSaved();}catch(e:any){window.alert(tx("Suppression impossible : ","Unable to delete: ","تعذر الحذف: ")+e.message)}finally{setBusy(false)}}
  async function approveTransfer(id:string){
    if(!canApprove)return;
    if(!window.confirm(tx("Approuver ce transfert ? Aucun stock ne bouge avant expédition.","Approve this transfer? No stock changes before dispatch.","هل تريد الموافقة على هذا التحويل؟ لن يتغير المخزون قبل الإرسال.")))return;
    setBusy(true);
    try{
      const {error}=await supabase!.rpc("approve_stock_transfer",{p_company_id:companyId,p_transfer_id:id});
      if(error)throw error;
      await load();
    }catch(e:any){window.alert(e.message)}
    finally{setBusy(false)}
  }
  async function dispatchTransfer(id:string){
    if(!canTransfer)return;
    if(!window.confirm(tx("Confirmer l’expédition ? Le stock source sera décrémenté.","Confirm dispatch? Source stock will be deducted.","تأكيد الإرسال؟ سيتم خصم الكمية من مخزون المصدر.")))return;
    setBusy(true);
    try{
      const {error}=await supabase!.rpc("dispatch_stock_transfer",{p_company_id:companyId,p_transfer_id:id});
      if(error)throw error;
      await load();
      await onSaved();
    }catch(e:any){window.alert(e.message)}
    finally{setBusy(false)}
  }
  async function receiveTransfer(row:any){
    if(!canReceive)return;
    const items=(row.stock_transfer_items||[]).map((it:any)=>{
      const remaining=Number(it.quantity)-Number(it.received_quantity||0);
      if(remaining<=0)return null;
      const raw=window.prompt(tx("Quantité reçue pour ","Quantity received for ","الكمية المستلمة لـ ")+(it.products?.sku||it.products?.name||tx("article","item","صنف"))+tx(" (reste "," (remaining "," (المتبقي ")+remaining+")",String(remaining));
      if(raw===null)return null;
      return {item_id:it.id,quantity:Number(raw)};
    }).filter((x:any)=>x&&Number.isFinite(x.quantity)&&x.quantity>0);
    if(!items.length)return;
    setBusy(true);
    try{
      const {error}=await supabase!.rpc("receive_stock_transfer",{p_company_id:companyId,p_transfer_id:row.id,p_lines:items});
      if(error)throw error;
      await load();
      await onSaved();
    }catch(e:any){window.alert(e.message)}
    finally{setBusy(false)}
  }
  async function approveCount(id:string){if(!canApprove)return;if(!window.confirm(tx("Valider cet inventaire ? Les écarts seront enregistrés dans les mouvements de stock.","Approve this stock count? Differences will be recorded as stock movements.","اعتماد هذا الجرد؟ سيتم تسجيل الفروقات ضمن حركات المخزون.")))return;setBusy(true);try{const {error}=await supabase!.rpc("approve_inventory_count",{p_company_id:companyId,p_count_id:id});if(error)throw error;await load();await onSaved();}catch(e:any){window.alert(e.message)}finally{setBusy(false)}}
  async function loadWarehouseCountItems(){if(!form.warehouse||!supabase)return;setBusy(true);try{const {data,error}=await supabase!.from("stock_balances").select("product_id").eq("company_id",companyId).eq("warehouse_id",form.warehouse);if(error)throw error;const ids=[...new Set((data||[]).map((x:any)=>x.product_id))];const existing=new Set(lines.map(x=>x.product_id));const newLines=ids.filter(id=>!existing.has(id)).map(product_id=>({product_id,quantity:"",unit_price:""}));setLines(v=>[...v,...newLines]);if(!newLines.length)window.alert(tx("Tous les articles avec stock sont déjà dans la liste.","All in-stock items are already on the list.","جميع الأصناف المتوفرة في المخزون موجودة بالفعل في القائمة."));}catch(e:any){window.alert(e.message)}finally{setBusy(false)}}
  const updateLine=(i:number,k:keyof Line,v:string)=>setLines(a=>a.map((x,n)=>n===i?{...x,[k]:v}:x));
  const removeLine=(i:number)=>setLines(a=>a.filter((_,n)=>n!==i));
  const reset=()=>{setForm({});setEditingId(null);setLines([{product_id:"",quantity:"",unit_price:""}])};
  async function submit(e:FormEvent){
    e.preventDefault();if(!supabase||!canWrite)return;setBusy(true);
    try{
      if(page==="locations"){
        const payload={warehouse_id:form.warehouse,parent_id:form.parent||null,code:form.code.trim(),name:form.name.trim(),location_type:form.location_type||"bin",capacity:form.capacity?Number(form.capacity):null,capacity_unit:form.capacity_unit||null,notes:form.note||null};
        const r=editingId?await supabase!.from("storage_locations").update(payload).eq("id",editingId).eq("company_id",companyId):await supabase!.from("storage_locations").insert({company_id:companyId,...payload});if(r.error)throw r.error;
      } else if(page==="categories"){
        const payload={name:form.name?.trim(),description:form.description?.trim()||null};
        const query=editingId
          ? supabase!.from("product_categories").update(payload).eq("id",editingId).eq("company_id",companyId)
          : supabase!.from("product_categories").insert({company_id:companyId,...payload});
        const r=await query;if(r.error)throw r.error;
      } else {
        const clean=lines.filter(x=>x.product_id&&(page==="inventory"?x.quantity!==""&&Number(x.quantity)>=0:Number(x.quantity)>0));
        if(!clean.length)throw new Error("Ajoutez au moins une ligne valide.");
        if(page==="transfers"){
          if(!form.source||!form.dest)throw new Error("Sélectionnez l'entrepôt source et l'entrepôt destination.");
          if(form.source===form.dest)throw new Error("L'entrepôt source et l'entrepôt destination doivent être différents.");
          const r=await supabase.rpc("create_stock_transfer",{p_company_id:companyId,p_transfer_number:form.number||"TRF-"+Date.now(),p_source_warehouse_id:form.source,p_destination_warehouse_id:form.dest,p_lines:clean.map(x=>({product_id:x.product_id,quantity:Number(x.quantity),unit_cost:Number(x.unit_price||0)})),p_notes:form.note||null});if(r.error)throw r.error;
        } else if(page==="inventory"){
          const r=await supabase.rpc("create_inventory_count_draft",{p_company_id:companyId,p_count_number:form.number||"INV-"+Date.now(),p_warehouse_id:form.warehouse,p_lines:clean.map(x=>({product_id:x.product_id,counted_quantity:Number(x.quantity)})),p_notes:form.note||null});if(r.error)throw r.error;
        
        }
      }
      reset();setFormOpen(false);setEditingId(null);await load();await onSaved();
    }catch(e:any){window.alert(e.message)}finally{setBusy(false)}
  }
  const productCost=products.reduce((n,p)=>n+Number(p.purchase_price||0)*Number(report.balances.filter((b:any)=>b.product_id===p.id).reduce((q:number,b:any)=>q+Number(b.quantity_on_hand||0),0)),0);
  const low=products.filter(p=>p.is_active).filter(p=>Number(report.balances.filter((b:any)=>b.product_id===p.id).reduce((q:number,b:any)=>q+Number(b.quantity_on_hand||0),0))<=Number(p.min_stock||0)).length;
  const stockQuantity=report.balances.reduce((n:number,x:any)=>n+Number(x.quantity_on_hand||0),0);
  const movementRows=report.movements||[];
  const inbound=movementRows.filter((x:any)=>String(x.movement_type||"").endsWith("_in")||x.movement_type==="opening").reduce((n:number,x:any)=>n+Number(x.quantity||0),0);
  const outbound=movementRows.filter((x:any)=>String(x.movement_type||"").endsWith("_out")).reduce((n:number,x:any)=>n+Number(x.quantity||0),0);
  const adjustments=movementRows.filter((x:any)=>!String(x.movement_type||"").endsWith("_in")&&!String(x.movement_type||"").endsWith("_out")&&x.movement_type!=="opening").reduce((n:number,x:any)=>n+Number(x.quantity||0),0);
  const reportCards=[{title:t.references,value:String(products.filter(p=>p.is_active).length)},{title:t.totalQty,value:stockQuantity.toLocaleString()},{title:t.stockValue,value:money(productCost)},{title:t.low,value:String(low)},{title:t.movements,value:String(movementRows.length)},{title:t.transfers,value:String((report.transfers||[]).length)}];
  const reportBars=[{label:t.inbound,value:inbound},{label:t.outbound,value:outbound},{label:t.adjustments,value:adjustments}];
  function exportReport(){
    const csv=[["Indicateur","Valeur"],[t.references,products.filter(p=>p.is_active).length],[t.totalQty,stockQuantity],[t.stockValue,productCost],[t.low,low],[t.movements,movementRows.length],[t.transfers,(report.transfers||[]).length],[t.inbound,inbound],[t.outbound,outbound],[t.adjustments,adjustments]].map(row=>row.map(v=>'"'+String(v??"").replace(/"/g,'""')+'"').join(";")).join("\\r\\n");
    const blob=new Blob(["\\ufeff"+csv],{type:"text/csv;charset=utf-8"});const url=URL.createObjectURL(blob);const a=document.createElement("a");a.href=url;a.download="rapport-stock-maintenance-"+start+"-"+end+".csv";a.click();URL.revokeObjectURL(url);
  }
  const lineEditor=<div className="ops-lines"><div className="ops-lines-head"><b>{t.product}</b><b>{t.qty}</b>{false&&<b>{t.price}</b>}<span/></div>{lines.map((line,i)=><div className="ops-line" key={i}><select value={line.product_id} onChange={e=>updateLine(i,"product_id",e.target.value)} required><option value="">{t.choose} {t.product}</option>{products.filter(p=>p.is_active).map(p=><option key={p.id} value={p.id}>{p.name} · {p.sku} · {categoryName(p.category_id)}</option>)}</select><input type="number" min={page==="inventory"?"0":"0.001"} step="0.001" placeholder={t.qty} value={line.quantity} onChange={e=>updateLine(i,"quantity",e.target.value)} required/>{false&&<input type="number" min="0" step="0.01" placeholder={t.price} value={line.unit_price} onChange={e=>updateLine(i,"unit_price",e.target.value)}/>}<button type="button" className="ops-icon-btn" onClick={()=>removeLine(i)} disabled={lines.length===1}><Trash2 size={15}/></button></div>)}<button type="button" className="ops-add-line" onClick={addLine}><Plus size={14}/>{t.addLine}</button></div>;
  if(page==="reports")return <section className="ops-wrap" dir={rtl?"rtl":"ltr"}><div className="panel"><div className="panel-head"><div><h3>{label||"Rapports & analyses"}</h3><p>{t.reportHint}</p></div><button type="button" className="secondary-btn" onClick={exportReport}>{tx("Exporter CSV","Export CSV","تصدير CSV")}</button></div><div className="ops-period"><label>{t.from}<input type="date" value={start} max={end} onChange={e=>setStart(e.target.value)}/></label><label>{t.to}<input type="date" value={end} min={start} onChange={e=>setEnd(e.target.value)}/></label></div><div className="ops-kpis">{reportCards.map(x=><div className="ops-kpi" key={x.title}><span>{x.title}</span><b>{x.value}</b></div>)}</div><div className="ops-comparison"><h4>{t.comparison}</h4>{reportBars.map(bar=><div className="ops-comparison-row" key={bar.label}><div><span>{bar.label}</span><b>{Number(bar.value).toLocaleString()}</b></div><div className="ops-comparison-track"><i style={{width:(Math.max(0,bar.value)/Math.max(1,...reportBars.map(x=>x.value))*100)+"%"}}/></div></div>)}</div><div className="ops-report-note"><BarChart3 size={18}/>{t.reportHint}</div></div></section>;
  return <section className="ops-wrap" dir={rtl?"rtl":"ltr"}>
    <div className="panel">
      <div className="panel-head"><div><h3>{label}</h3><p>{rows.length} {t.records}</p></div>{canCreateRecord&&<button type="button" className="primary-btn" onClick={()=>{reset();setForm({warehouse:defaultWarehouseId,source:defaultWarehouseId});setFormOpen(true);}}> <Plus size={15}/>{t.add}</button>}</div>
      {formOpen&&<ModalPortal><div className="modal-backdrop"><form className="modal-card ops-form" onSubmit={submit}><div className="modal-head"><div><span className="eyebrow">{editingId?t.edit.toUpperCase():t.newRecord.toUpperCase()}</span><h3>{editingId?t.edit+" · "+label:t.add+" · "+label}</h3></div><button type="button" className="ops-icon-btn" onClick={()=>{setFormOpen(false);reset();}} disabled={busy}><X size={16}/></button></div><fieldset className="ops-fieldset" disabled={!canWrite}>
        {page==="locations"&&<div className="ops-fields">
          <label>{t.warehouse}<select disabled={warehouses.length===1} value={form.warehouse||defaultWarehouseId} onChange={e=>setForm({...form,warehouse:e.target.value})} required><option value="">—</option>{warehouses.map(w=><option key={w.id} value={w.id}>{w.name}</option>)}</select></label>
          <label>{t.locationCode}<input value={form.code||""} onChange={e=>setForm({...form,code:e.target.value.toUpperCase()})} required placeholder="A-01-02"/></label>
          <label>{t.name}<input value={form.name||""} onChange={e=>setForm({...form,name:e.target.value})} required/></label>
          <label>{t.locationType}<select value={form.location_type||"bin"} onChange={e=>setForm({...form,location_type:e.target.value})}><option value="zone">{locationTypeLabel("zone")}</option><option value="aisle">{locationTypeLabel("aisle")}</option><option value="rack">{locationTypeLabel("rack")}</option><option value="shelf">{locationTypeLabel("shelf")}</option><option value="bin">{locationTypeLabel("bin")}</option><option value="receiving">{locationTypeLabel("receiving")}</option><option value="shipping">{locationTypeLabel("shipping")}</option><option value="quarantine">{locationTypeLabel("quarantine")}</option></select></label>
          <label>{t.parent}<select value={form.parent||""} onChange={e=>setForm({...form,parent:e.target.value})}><option value="">— {t.root} —</option>{rows.filter(x=>x.warehouse_id===form.warehouse).map(x=><option key={x.id} value={x.id}>{x.code} · {x.name}</option>)}</select></label>
          <label>{t.capacity}<input type="number" min="0" step="0.01" value={form.capacity||""} onChange={e=>setForm({...form,capacity:e.target.value})}/></label>
          <label>{t.capacityUnit}<input value={form.capacity_unit||""} onChange={e=>setForm({...form,capacity_unit:e.target.value})} placeholder="Palette, m³, kg..."/></label>
          <label className="ops-wide">{t.note}<input value={form.note||""} onChange={e=>setForm({...form,note:e.target.value})}/></label>
        </div>}
        {page==="categories"&&<div className="ops-fields">
          <label>{t.categoryName}<input value={form.name||""} onChange={e=>setForm({...form,name:e.target.value})} required/></label>
          <label>{t.desc}<input value={form.description||""} onChange={e=>setForm({...form,description:e.target.value})}/></label>
          {editingId&&<button type="button" className="secondary-btn ops-wide" onClick={()=>{setEditingId(null);reset()}}><X size={14}/> {t.cancel}</button>}
        </div>}
        {page==="transfers"&&<><div className="ops-fields">
          <label>{t.number}<input value={form.number||""} onChange={e=>setForm({...form,number:e.target.value})} placeholder="TRF-0001"/></label>
          <label>{t.source}<select disabled={warehouses.length===1} value={form.source||defaultWarehouseId} onChange={e=>setForm({...form,source:e.target.value})} required><option value="">—</option>{warehouses.map(w=><option key={w.id} value={w.id}>{w.name}</option>)}</select></label>
          <label>{t.dest}<select disabled={warehouses.length===1} value={form.dest||""} onChange={e=>setForm({...form,dest:e.target.value})} required><option value="">—</option>{warehouses.map(w=><option key={w.id} value={w.id}>{w.name}</option>)}</select></label>
          <label>{t.note}<input value={form.note||""} onChange={e=>setForm({...form,note:e.target.value})}/></label>
        </div>{lineEditor}</>}
        {page==="inventory"&&<><div className="ops-fields">
          <label>{t.number}<input value={form.number||""} onChange={e=>setForm({...form,number:e.target.value})} placeholder="INV-0001"/></label>
          <label>{t.warehouse}<select disabled={warehouses.length===1} value={form.warehouse||defaultWarehouseId} onChange={e=>setForm({...form,warehouse:e.target.value})} required><option value="">—</option>{warehouses.map(w=><option key={w.id} value={w.id}>{w.name}</option>)}</select></label>
          <label className="ops-wide">{t.note}<input value={form.note||""} onChange={e=>setForm({...form,note:e.target.value})}/></label>
        </div><div className="ops-actions"><button type="button" className="secondary-btn" disabled={!form.warehouse||busy} onClick={()=>void loadWarehouseCountItems()}>{tx("Charger les articles du stock","Load stock items","تحميل أصناف المخزون")}</button></div>{lineEditor}</>}
        <div className="ops-actions"><button type="submit" className="primary-btn" disabled={busy||loading||!canWrite}><Plus size={15}/>{busy?t.loading:t.save}</button></div>
      </fieldset>{!canWrite&&<p className="ops-readonly">Mode consultation · les modifications sont désactivées.</p>}</form></div></ModalPortal>}
    </div>
    <div className="panel"><div className="panel-head"><div><h3>{label} · Historique</h3><p>{rows.length} enregistrement(s)</p></div></div>{loading?<div className="ops-empty">{t.loading}</div>:rows.length===0?<div className="ops-empty">{t.empty}</div>:<div className="table-wrap"><table><thead><tr>{page==="locations"?<><th>{t.warehouse}</th><th>{t.locationCode}</th><th>{t.name}</th><th>{t.locationType}</th><th>{t.parent}</th><th>{t.capacity}</th>{canRowActions&&<th>{t.action}</th>}</>:page==="categories"?<><th>{t.name}</th><th>{t.desc}</th>{canWrite&&<th>{t.action}</th>}</>:page==="transfers"?<><th>{t.number}</th><th>{t.source}</th><th>{t.dest}</th><th>{t.date}</th><th>{t.status}</th></>:page==="inventory"?<><th>{t.number}</th><th>{t.warehouse}</th><th>{t.date}</th><th>{t.status}</th><th>{t.diff}</th>{(canApprove||canDeleteRecord)&&<th>{t.validation}</th>}</>:null}</tr></thead><tbody>{rows.map(r=><tr key={r.id}>{page==="locations"?<><td>{r.warehouses?.name||"—"}</td><td>{r.code}</td><td>{r.name}</td><td>{locationTypeLabel(r.location_type)}</td><td>{r.parent?.name||"—"}</td><td>{r.capacity??"—"} {r.capacity_unit||""}</td>{canRowActions&&<td>{canEditRecord&&<button type="button" className="ops-icon-btn" title="Modifier" onClick={()=>{setEditingId(r.id);setForm({warehouse:r.warehouse_id||"",parent:r.parent_id||"",code:r.code||"",name:r.name||"",location_type:r.location_type||"bin",capacity:r.capacity==null?"":String(r.capacity),capacity_unit:r.capacity_unit||"",note:r.notes||""});setFormOpen(true)}}><Pencil size={14}/></button>}{canDeleteRecord&&<button type="button" className="ops-icon-btn danger-action" title="Désactiver" onClick={()=>void deleteDraft(r)}><X size={14}/></button>}</td>}</>:page==="categories"?<><td>{r.name}</td><td>{r.description||"—"}</td>{canRowActions&&<td>{canEditRecord&&<button type="button" className="ops-icon-btn" title="Modifier" onClick={()=>{setEditingId(r.id);setForm({name:r.name||"",description:r.description||""});setFormOpen(true)}}><Pencil size={14}/></button>}{canDeleteRecord&&<button type="button" className="ops-icon-btn danger-action" title="Supprimer" onClick={()=>void deleteDraft(r)}><X size={14}/></button>}</td>}</>:page==="transfers"?<><td>{r.transfer_number}</td><td>{r.source?.name||"—"}</td><td>{r.destination?.name||"—"}</td><td>{new Date(r.transfer_date).toLocaleDateString()}</td><td><span className={"status-pill "+(r.status==="completed"?"positive":r.status==="rejected"?"negative":"warning")}>{r.status}</span><small>{(r.stock_transfer_items||[]).map((it:any)=>`${it.products?.sku||it.products?.name}: ${it.received_quantity||0}/${it.quantity}`).join(" · ")}</small>{canApprove&&r.status==="draft"&&<><button type="button" className="ops-icon-btn" disabled={busy} onClick={()=>void approveTransfer(r.id)}>{tx("Approuver","Approve","موافقة")}</button></>}{canTransfer&&r.status==="approved"&&<button type="button" className="ops-icon-btn" disabled={busy} onClick={()=>void dispatchTransfer(r.id)}>{tx("Expédier","Dispatch","إرسال")}</button>}{canReceive&&["in_transit","partially_received"].includes(r.status)&&<button type="button" className="primary-btn" disabled={busy} onClick={()=>void receiveTransfer(r)}>{tx("Réceptionner","Receive","استلام")}</button>}</td></>:page==="inventory"?<><td>{r.count_number}</td><td>{r.warehouses?.name||"—"}</td><td>{new Date(r.count_date).toLocaleDateString()}</td><td>{r.status}</td><td>{(r.inventory_count_items||[]).reduce((n:number,x:any)=>n+Math.abs(Number(x.difference||0)),0)}</td>{(canApprove||canDeleteRecord)&&<td>{r.status==="draft"&&canApprove?<><button type="button" className="primary-btn" disabled={busy} onClick={()=>void approveCount(r.id)}>{tx("Valider & appliquer","Approve & apply","اعتماد وتطبيق")}</button>{canDeleteRecord&&<button type="button" className="ops-icon-btn danger-action" disabled={busy} onClick={()=>void deleteDraft(r)} title="Supprimer le brouillon"><X size={14}/></button>}</>:r.status==="draft"?"En attente de validation":"—"}</td>}</>:null}</tr>)}</tbody></table></div>}</div>
  </section>;
}
