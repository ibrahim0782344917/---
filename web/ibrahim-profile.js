const root='/ibrahim-khalil';
const pages=[
['','الرئيسية','إبراهيم خليل','الموقع التعريفي الشخصي والمهني','<section><h2>عن إبراهيم خليل</h2><p>المعروف باسم السيد إبراهيم العاني. نشاطه في بغداد، العراق، ويشمل بيع الأعشاب والعسل والزيوت والمنتجات الطبيعية.</p><a href="'+root+'/about">السيرة المهنية</a></section><section><h2>مجالات النشاط</h2><p>منتجات غذائية وطبيعية.</p><a href="'+root+'/activities">استكشف مجالات النشاط</a></section>'],
['/about','السيرة المهنية','السيرة المهنية','إبراهيم خليل ياسين','<section><h2>نبذة تعريفية</h2><p>إبراهيم خليل، المعروف باسم السيد إبراهيم العاني، يعمل في مجال الأعشاب والعسل والزيوت والمنتجات الطبيعية في العراق.</p><p>هذه المعلومات مقدمة من النشاط نفسه وليست سيرة مستقلة موثقة إعلامياً.</p></section>'],
['/activities','مجالات النشاط','مجالات النشاط','الأعشاب والعسل والزيوت والمنتجات الطبيعية','<section><h2>فئات المنتجات</h2><div class="tags"><span>العسل</span><span>الأعشاب</span><span>الزيوت النباتية</span><span>خل التفاح</span><span>المنتجات الغذائية</span></div><p>هذه الصفحة للتعريف بالمنتجات ولا تقدم ادعاءات علاجية أو بديلاً عن الرعاية الطبية.</p></section>'],
['/media','الإعلام والمصادر','الإعلام والمصادر','قسم مخصص للتغطية الإعلامية المستقلة','<section><h2>التغطية الصحفية الخارجية</h2><p>لم تُضف بعد روابط صحفية مستقلة متحقق منها.</p><p>تُدرج هنا فقط التغطيات الحقيقية مع المصدر وتاريخ النشر والرابط الأصلي. صفحات هذا الموقع محتوى تعريفي ذاتي وليست مقالات صحفية مستقلة.</p></section>'],
['/contact','التواصل','التواصل والحسابات','روابط خارجية مقدمة من صاحب الطلب','<section><h2>إنستغرام</h2><a href="https://www.instagram.com/gggy97thh/" rel="noopener noreferrer">@gggy97thh</a><p>الرابط مقدم من صاحب الطلب، ولم يتم التحقق مستقلاً من ملكيته.</p></section><section><h2>فيسبوك</h2><a href="https://www.facebook.com/share/1J46nRq5pH/" rel="noopener noreferrer">صفحة فيسبوك السابقة</a></section>'],
['/en','English','Ibrahim Khalil','Personal and professional profile','<section><h2>About</h2><p>Ibrahim Khalil Yassin, also known as Ibrahim Al-Ani, works in the natural products trade in Baghdad, Iraq. His business includes herbs, honey, and vegetable oils. This is a self-published profile, not independent journalism.</p></section><section><h2>Contact</h2><a href="https://www.instagram.com/gggy97thh/" rel="noopener noreferrer">Instagram</a></section>']
];
const css='*{box-sizing:border-box}body{margin:0;background:#f7f6ef;color:#23392f;font:17px/1.8 system-ui,Arial,sans-serif}header{background:#14392d;color:white;padding:20px 5%;display:flex;flex-wrap:wrap;gap:20px;align-items:center;justify-content:space-between}.brand{font-size:22px;color:white;font-weight:750;text-decoration:none}.brand small{display:block;font-size:12px;color:#c7d9cd;font-weight:400;letter-spacing:1px}nav{display:flex;gap:12px;flex-wrap:wrap}nav a{color:#e4eee8;font-size:14px;text-decoration:none}nav a[aria-current]{border-bottom:2px solid #d8bb80}main{max-width:1000px;margin:auto;padding:25px 18px 48px}.hero{background:#173e30;color:#fff;padding:clamp(26px,6vw,60px);border-radius:24px}.hero p{color:#d7e5dc}.kicker{color:#dfc58c;font-size:14px}h1{font-size:clamp(32px,6vw,54px);line-height:1.25;margin:12px 0}h2{font-size:23px;margin:0 0 12px}section{background:white;border:1px solid #dce3d8;padding:24px;border-radius:18px;margin-top:18px}a{color:#25674e}a:focus-visible{outline:3px solid #b28c41;outline-offset:3px}.tags{display:flex;flex-wrap:wrap;gap:9px}.tags span{background:#e9f0e6;border-radius:30px;padding:7px 14px}footer{text-align:center;color:#536459;border-top:1px solid #d9e1d4;padding:24px;font-size:14px}';
export function handleIbrahimProfile(req,res,pathname){
 if(pathname!==root && !pathname.startsWith(root+'/'))return false;
 if(req.method!=='GET'&&req.method!=='HEAD')return false;
 let body,type;
 if(pathname===root+'/style.css'){body=css;type='text/css; charset=utf-8';}
 else{
 const suffix=pathname.slice(root.length).replace(/\/$/,'');
 const page=pages.find(p=>p[0]===suffix);
 if(!page)return false;
 const en=suffix==='/en';
 const nav=pages.map(p=>'<a href="'+root+p[0]+'"'+(p[0]===suffix?' aria-current="page"':'')+'>'+p[1]+'</a>').join('');
 body='<!doctype html><html lang="'+(en?'en':'ar')+'" dir="'+(en?'ltr':'rtl')+'"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>'+page[2]+' | Ibrahim Khalil</title><meta name="description" content="'+page[3]+'"><link rel="stylesheet" href="'+root+'/style.css"></head><body><header><a class="brand" href="'+root+'">إبراهيم خليل<small>IBRAHIM KHALIL</small></a><nav>'+nav+'</nav></header><main><div class="hero"><div class="kicker">BAGHDAD · IRAQ</div><h1>'+page[2]+'</h1><p>'+page[3]+'</p></div>'+page[4]+'</main><footer>'+(en?'Self-published profile':'موقع تعريفي ذاتي')+' · Ibrahim Khalil</footer></body></html>';
 type='text/html; charset=utf-8';
 }
 res.writeHead(200,{'content-type':type,'cache-control':'no-store'});
 res.end(req.method==='HEAD'?undefined:body);return true;
}
