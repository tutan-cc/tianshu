# Articulated thigh-knee-shin sweep. Radius of the front knee bends independently
# of the popliteal crease. Local axis +Z points away from the seated guest.
def trousers(s,bath):
 setgroup('Soak' if bath else 'Seated')
 if bath:
  stations=[(-.17,.613,.098,.101,0),(-.05,.623,.11,.098,0),(.073,.626,.108,.1,1),(.151,.633,.104,.093,1),(.248,.633,.099,.09,1),(.305,.631,.094,.088,2),(.344,.628,.089,.085,4),(.383,.623,.088,.083,6),(.418,.618,.086,.082,8),(.446,.613,.084,.079,11)]
 else:
  stations=[(-.19,.486,.111,.105,0),(-.045,.501,.112,.107,-1),(.11,.505,.106,.096,-1),(.224,.51,.095,.084,0),(.326,.51,.084,.08,1),(.39,.505,.075,.075,10),(.435,.497,.072,.071,24),(.465,.474,.071,.07,48),(.479,.437,.065,.066,72),(.488,.388,.065,.068,81),(.496,.336,.066,.068,82),(.501,.27,.062,.063,84),(.511,.199,.057,.055,83),(.518,.158,.056,.056,81),(.524,.133,.057,.056,82)]
 def part(u,v,cuff=0):
  z,y,w,r,a=interp(stations,v)
  z+=s*.008+(.008 if bath else .092)*v**1.75
  if bath:z-=.002*sin(v*pi)**2
  a=a*pi/180.
  x=s*(.087+.031*sin(v*pi*.91)**2+.045*v) if not bath else s*(.089+.056*np.sin(v*1.53)**1.39)
  # soft folds follow the weave and deepen around inner knee and hip
  crease=np.zeros_like(u)
  for mid,skew,depth,step,spot in [(.126,.042,.009,.016,1),(.19,-.038,.006,.013,1),(.22,.023,.003,.01,0),(.307,.065,.003,.013,-1),(.375,.05,.004,.012,1),(.483,-.055,.005,.012,1),(.67,.04,.007,.014,-1),(.728,-.02,.004,.013,1),(.84,.029,.004,.013,1),(.914,-.046,.006,.013,0),(.954,.01,.004,.009,1)]:
   dist=(v-mid-skew*sin(u)*s-.012*sin(2*u+24*mid+s*.3))/step
   crease+=2.15*depth*dist*np.exp(-dist**2)*(.55+.35*cos(u-spot*s))
  seam=np.exp(-((abs(u)-1.596-.074*sin(v*8))/.026)**2)
  fold=.0012*sin(7*u+v*8)+.0014*cos(3*u+s*v*5)+.001*sin(4*u-v*4)+.00065*seam+crease
  w+=cuff+fold;r+=cuff+fold
  d=arr(w*sin(u),r*cos(u)*cos(a),r*cos(u)*sin(a))
  p=arr(x,y,z)+d
  occl=(.89+.1*cos(u)-.14*seam-.10*np.exp(-((v-.96)/.035)**2))*(1.-.32*np.exp(-((sin(u)*s+.96)/.24)**2)*np.exp(-((v-.14)/.30)**2))
  return p,d,arr(u*.091,v*.951),occl+crease*13
 u,v=polar(131,96)
 p,d,uv,ao=part(u,v)
 put(p,d,'49535e','cotton',uv,ao)
 for side in [-1,1]:
  t=np.linspace(.046,.986,105)
  theta=side*(1.59+.074*sin(8*t)-.045)
  line=part(theta,t)[0]
  pipe(line,.00094,'353a47','cotton',6)
 u,v=polar(15,72)
 shift=.082 if bath else .014
 for k in range(2 if bath else 1):
  t=1-(k+1)*shift+v*shift
  p,d,uv,ao=part(u,t,(.004+.0038*sin(v*pi)**.42) if bath else .0017*sin(v*pi))
  put(p,d,'606872' if bath else '454951','cotton',uv,ao*(.86+.17*sin(v*pi)))
  pipe(p[1],.0012,'333a45','cotton',7)
  pipe(p[-1],.0014,'2e333e','cotton',7)
  if bath and k==0:put(arr(p[-1,:,0],p[-1,:,1],p[-1,:,2])[None]+np.linspace(0,1,3)[:,None,None]*(-d[-1]*.47),A([0,0.,1.]),'26272c')
def calf(s):
 setgroup('Soak')
 # the inside of the bucket is centred at (0, .045, .835)
 u,v=polar(74,64)
 x,y,z,w,r,a=interp([(.139,.626,.351,.066,.063,4),(.146,.618,.422,.066,.066,9),(.147,.608,.465,.066,.064,15),(.146,.592,.506,.064,.062,26),(.145,.569,.534,.061,.062,47),(.14,.533,.562,.055,.055,60),(.133,.494,.585,.05,.054,62),(.126,.45,.615,.053,.059,62),(.118,.392,.654,.054,.057,64),(.11,.337,.69,.049,.053,68),(.098,.276,.723,.043,.046,70),(.093,.228,.751,.038,.04,73),(.089,.171,.769,.034,.037,79),(.087,.131,.774,.034,.04,81),(.087,.085,.776,.032,.036,83)],v)
 a=a*pi/180.
 z+=s*.005
 r*=1+.027*cos(3*u+.53*s)+.047*np.exp(-((v-.255)/.083)**2)*np.exp(-(u/.66)**2)
 d=arr(s*w*sin(u),r*cos(u)*cos(a),r*cos(u)*sin(a))
 p=arr(s*x,y,z)+d
 ao=(.79+.144*np.sin(v*pi)**.5+.069*cos(u))*(.52+.48*np.clip((v-.105)*9.,0.,1.))
 ao*=1-.089*np.exp(-((v-.265)/.053)**2)*np.cos(u)**4-.064*np.exp(-((v-.31)/.032)**2)*np.exp(-((np.abs(u)-1.02)/.46)**2)
 ao*=.91+.09*np.clip(1.7*cos(u)+.3,0,1)
 put(p,d,'d69f83','skin',shade=ao)
def foot(s,soak):
 y=.055 if soak else .023
 z=(.759+s*.005 if soak else .611+s*.008)
 x=(.087 if soak else .136)*s
 def pos(px,py,pz):return arr(x+s*(px+pz*.09),y+py,z+pz)
 setgroup('Soak' if soak else 'Sliders')
 u,v=polar(43,52)
 zz,h,r,w=interp([(-.039,.034,.006,.007),(-.03,.038,.028,.027),(.003,.054,.054,.034),(.033,.051,.051,.038),(.072,.039,.038,.041),(.113,.031,.031,.049),(.137,.026,.026,.052),(.158,.022,.021,.048),(.17,.02,.017,.032),(.173,.019,.009,.006)],v)
 d=arr(s*w*sin(u),r*cos(u),0)
 p=pos(0,h,zz)+d
 put(p,d,'d79f81','skin',shade=.86+.1*cos(u))
 for k in range(5):
  a=[-.034,-.009,.011,.0285,.043][k];l=[.035,.033,.03,.025,.019][k];r=[.0146,.0115,.0102,.009,.0085][k]
  t=.174-k**1.74*.00185
  sph(pos(a,.019-k*.001,t),(r,r*1.12,l),'d39a7d','skin',s*.09,22)
  sph(pos(a,.019-k*.001+r*1.05,t+l*.38),(r*.69,.0014,l*.289),'e4bca7','skin',s*.095,14)
 if soak:
  u1,v1=polar(12,36)
  put(pos(.067*v1*sin(u1),.048-y,.085+.15*v1*cos(u1)),A([0,1,0]),'362315','shadow',arr(v1,v1))
  return
 column([(x,.044,z,.029,.036),(x,.083,z,.036,.043),(x,.114,z,.037,.039),(x,.17,z,.039,.042),(x,.226,z,.041,.044)],'d1987d','skin')
 # Cream woven spa slipper, bound toe strap, dark olive piping
 def sole(bottom,top,mode,col):
  u,v=polar(54,36)
  t,w=interp([(-.059,.005),(-.057,.023),(-.044,.042),(-.015,.049),(.03,.05),(.082,.052),(.161,.06),(.194,.057),(.219,.044),(.229,.021),(.23,.003)],v)
  powr=lambda a:np.sign(a)*abs(a)**.32
  d=arr(s*w*powr(sin(u)),(top-bottom)/2*powr(cos(u)),0)
  p=pos(0,(bottom+top)*.5-y+.008*((t+.059)/.29)**6,t)+d
  put(p,d,col,mode)
 sole(.002,.016,'plain','7c684e');sole(.015,.024,'cotton','d7b98a')
 u,v=polar(30,42);u*=.537
 zz=.069+.10*v+.014*sin(u)**2
 d=arr(s*.061*sin(u),(.082-.027*v)*cos(u),0)
 p=pos(0,.006,zz)+d
 put(p,d,'e4cfac','cotton',arr(u*.072,v*.11),.91+.084*cos(u))
 for j in [0,4,-4,-1]:pipe(p[j],.0023,'506651' if j in [4,-4] else 'c8ab81','cotton')
 # Wearer's own brown lace-ups
 setgroup('LaceUps')
 sole(.002,.022,'plain','211a16');sole(.022,.029,'leather','724835')
 column([(x,.064,z,.035,.039),(x,.152,z,.039,.046),(x,.209,z,.04,.05)],'393334','cotton')
 u,v=polar(63,56)
 t,w,h=interp([(-.054,.005,.021),(-.05,.025,.066),(-.035,.04,.089),(-.01,.046,.095),(.02,.047,.102),(.046,.047,.103),(.081,.05,.086),(.111,.055,.061),(.137,.057,.052),(.173,.056,.052),(.199,.05,.049),(.222,.037,.041),(.23,.021,.033),(.232,.002,.017)],v)
 d=arr(s*w*sin(u),h*(.5+.5*cos(u)),0.)
 p=pos(0,.027-y,t)+d
 put(p,d,'72422f','leather',shade=.81+.116*cos(u))
 for k in (14,32,41,42):pipe(p[k],.001,'43251a','leather',6)
 for i in range(5):
  for b in [-1,1]:
   u0=np.linspace(-.463,.463,11)
   tt=.042+.014*i+.0068*b*u0
   yy=.027+.106-.485*(tt-.045)-.009*sin(u0*2)**2
   pipe(pos(.047*sin(u0),yy-y+.003,tt),.0023,'261913')
 setgroup('Contact')
 u,v=polar(7,40)
 # A compact contact footprint under each shoe
 q=pos(.083*v*sin(u),.022-y,.085+.185*v*cos(u))
 put(q,A([0,1,0]),'261913','shadow',arr(v,v))
for s in [-1,1]:
 trousers(s,False);trousers(s,True);calf(s);foot(s,True);foot(s,False)
for g,h in [('Soak',.615),('Seated',.49)]:
 setgroup(g)
 sph([0,h,-.019],[.202,.116,.207],'39424d','cotton',seg=44)
