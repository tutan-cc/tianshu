# Receptionist. Measured portrait landmarks are mapped to a round cranium,
# facial relief, separate ears, chignon, fitted tunic, limbs and standing shoes.
meter=.000462
def Y(p):return 1.687-(p-56)*meter
def photo(x,y):return arr(x/1024.,y/1536.)
def silhouette(seq,rows,segments):
 u,v=polar(rows,segments)
 y=seq[0][0]+(seq[-1][0]-seq[0][0])*v
 return (u,y,*np.moveaxis(Pchip(A(seq)[:,0],A(seq)[:,1:])(y),-1,0))
setgroup("Face")
# Each row records level, half width, depth radius and depth of the central face
u,h,r,depth,front=silhouette([(58,3,.002,.005),(66,50,.027,.037),(89,92,.053,.063),(120,127,.074,.081),(167,152,.090,.093),(219,168,.101,.098),(262,174,.104,.098),(298,172,.102,.097),(327,158,.097,.093),(351,149,.096,.093),(380,142,.092,.094),(408,135,.086,.094),(440,127,.077,.095),(468,115,.068,.094),(490,100,.059,.091),(512,79,.047,.09),(537,45,.032,.086),(548,20,.018,.080),(551,.4,.002,.067)],139,152)
x=sin(u)*r
c=cos(u)
z=front-depth+depth*c
def ga(a,b,i,j):return np.exp(-((x-a)/i)**2-((h-b)/j)**2)
relief=.010*ga(0,377,24,69)+.017*ga(0,405,27,24)+.006*ga(0,451,48,24)+.003*ga(0,470,43,13)+.003*ga(0,510,60,24)
for t in [-1,1]:
 relief+=.006*ga(64*t,278,50,25)-.0064*ga(61*t,326,44,29)+.006*ga(90*t,373,49,32)+.0055*ga(29*t,407,13,17)+.002*ga(54*t,325,19,14)
z+=relief*np.clip(c*2,0,1)
p=arr(x*meter,Y(h),z)
# Proportional UV falloff towards the ears
put(p,arr(sin(u),0,c),'ffffff','portrait',photo(515+x*.983,h),.98+.02*c)
setgroup('Hair')
u,v=polar(55,104)
edge=214+104*(1.-cos(u))**.76+102*np.clip(1.-cos(u),0,1)**1.6-17*sin(2*u)
h=57+(edge-57)*v
r=np.sqrt(np.maximum(0.,1-((h-259)/204)**2))
off=np.clip((h-280)/170.,0,1)
d=arr(.0817*r*sin(u),0,.104*r*cos(u))
p=d+arr(0,Y(h),-.007-.045*off)
# keep the original parting on the front
p[...,2]-=.022*np.maximum(cos(u),0)**4
put(p,d,'231c19','silk',arr(u,h*.004))
sph((0,1.511,-.084),(.058,.052,.052),'231e1c','silk',seg=50)
for j in range(12):
 a=np.linspace(-2.43,2.47,36);g=j*pi/6
 pipe(arr(.058*sin(a)*cos(g),1.511+.052*sin(a)*sin(g),-.084-.052*cos(a)),.0014,'302825','silk',7)
for s in [-1,1]:
 setgroup('Face')
 u,v=polar(24,32)
 a=(v-.5)*pi*.995
 d=arr(s*.012*cos(a)*sin(u),.0265*sin(a),.014*cos(a)*cos(u))
 p=arr(s*(.0725+.0045*sin(a)),1.547,.011)+d
 put(p,d,'ffe9df','ear',photo(515+s*(154+10*sin(u)*cos(a)+5*sin(a)),360-49*sin(a)))
 setgroup('Hair')
 sph((s*.0685,1.526,.024),(.0044,.0044,.0044),'fdebc8','metal')
 sph((s*.0676,1.528,.0274),(.0014,.0013,.0013),'ffffff')
setgroup("Uniform")
u,h,r,f,b=silhouette([(419,81,.034,.034),(505,90,.04,.039),(545,94,.042,.042),(568,98,.045,.047),(612,119,.056,.056),(632,134,.067,.07),(660,196,.081,.081),(711,350,.089,.094),(755,356,.098,.093),(830,320,.116,.086),(922,281,.132,.079),(992,265,.132,.083),(1080,254,.113,.083),(1190,231,.091,.081),(1295,212,.085,.078),(1333,210,.088,.08),(1362,217,.091,.084),(1464,255,.101,.103),(1535,278,.106,.11)],92,88)
x=r*sin(u);z=(f-b)*.5+(f+b)*.5*cos(u)
z+=.008*np.exp(-((h-946)/116)**2-((abs(x)-122)/99)**2)*np.maximum(0,cos(u))
p=arr(x*meter,Y(h),z)
put(p,arr(sin(u),0,cos(u)),'ffffff','tunic',photo(510+x*.964,np.clip(h,430,1526)))
for s in [-1,1]:
 u,h,x0,r,rz=silhouette([(712,340,4,.009),(741,339,24,.046),(800,337,52,.069),(882,338,66,.073),(973,338,73,.07),(1012,338,77,.068),(1039,338,72,.068)],30,44)
 xx=x0+sin(u)*r
 hh=h-33*(h-712)/327*np.maximum(0,(xx-274)/142)
 d=arr(s*r*sin(u)*meter,0,rz*cos(u))
 put(arr(s*x0*meter,Y(hh),0)+d,d,'ffffff','tunic',photo(509+s*(x0+.909*r*sin(u)),hh-5))
 column([(s*.158,1.249,0,.031,.031),(s*.16,1.2,0,.033,.033),(s*.159,1.099,.014,.028,.03),(s*.159,1.056,.018,.027,.026),(s*.155,.993,.044,.029,.03),(s*.139,.85,.092,.02,.018),(s*.134,.812,.104,.019,.015)],'e7b597','skin')
 sph((s*.133,.792,.109),(.019,.041,.018),'e6b397','skin')
 for i in range(4):
  a=.12+.009*i
  sph((s*a,.752+.006*abs(1.3-i),.119),(.005,.026,.007),'dca685','skin',seg=14)
 sph((s*.115,.788,.117),(.008,.023,.01),'e3b397','skin')
column([(0,1.048,0,.103,.078),(0,.981,0,.121,.098),(0,.901,0,.136,.11),(0,.779,0,.139,.105),(0,.638,0,.137,.101),(0,.508,0,.135,.095),(0,.495,0,.133,.094)],'2a443b','cotton')
for s in [-1,1]:
 column([(s*.069,.541,0,.05,.049),(s*.062,.465,0,.045,.05),(s*.059,.4,-.009,.049,.057),(s*.056,.336,-.014,.049,.058),(s*.055,.183,-.012,.031,.035),(s*.058,.091,0,.024,.031),(s*.057,.046,.023,.031,.054)],'bf9177','skin')
 sph((s*.062,.043,.047),(.042,.039,.115),'251e1b','leather',s*.092)
 sph((s*.061,.024,-.01),(.032,.024,.038),'221c1a')
setgroup('HostShadow')
u,v=polar(14,48)
put(arr(.36*v*sin(u),.002,.24*v*cos(u)),[0,1,0],'151009','shadow',arr(v,v))
