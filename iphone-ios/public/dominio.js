(function dartProgram(){function copyProperties(a,b){var t=Object.keys(a)
for(var s=0;s<t.length;s++){var r=t[s]
b[r]=a[r]}}function mixinPropertiesHard(a,b){var t=Object.keys(a)
for(var s=0;s<t.length;s++){var r=t[s]
if(!b.hasOwnProperty(r)){b[r]=a[r]}}}function mixinPropertiesEasy(a,b){Object.assign(b,a)}var z=function(){var t=function(){}
t.prototype={p:{}}
var s=new t()
if(!(Object.getPrototypeOf(s)&&Object.getPrototypeOf(s).p===t.prototype.p))return false
try{if(typeof navigator!="undefined"&&typeof navigator.userAgent=="string"&&navigator.userAgent.indexOf("Chrome/")>=0)return true
if(typeof version=="function"&&version.length==0){var r=version()
if(/^\d+\.\d+\.\d+\.\d+$/.test(r))return true}}catch(q){}return false}()
function inherit(a,b){a.prototype.constructor=a
a.prototype["$i"+a.name]=a
if(b!=null){if(z){Object.setPrototypeOf(a.prototype,b.prototype)
return}var t=Object.create(b.prototype)
copyProperties(a.prototype,t)
a.prototype=t}}function inheritMany(a,b){for(var t=0;t<b.length;t++){inherit(b[t],a)}}function mixinEasy(a,b){mixinPropertiesEasy(b.prototype,a.prototype)
a.prototype.constructor=a}function mixinHard(a,b){mixinPropertiesHard(b.prototype,a.prototype)
a.prototype.constructor=a}function lazy(a,b,c,d){var t=a
a[b]=t
a[c]=function(){if(a[b]===t){a[b]=d()}a[c]=function(){return this[b]}
return a[b]}}function lazyFinal(a,b,c,d){var t=a
a[b]=t
a[c]=function(){if(a[b]===t){var s=d()
if(a[b]!==t){A.mM(b)}a[b]=s}var r=a[b]
a[c]=function(){return r}
return r}}function makeConstList(a,b){if(b!=null)A.a(a,b)
a.$flags=7
return a}function convertToFastObject(a){function t(){}t.prototype=a
new t()
return a}function convertAllToFastObject(a){for(var t=0;t<a.length;++t){convertToFastObject(a[t])}}var y=0
function instanceTearOffGetter(a,b){var t=null
return a?function(c){if(t===null)t=A.hF(b)
return new t(c,this)}:function(){if(t===null)t=A.hF(b)
return new t(this,null)}}function staticTearOffGetter(a){var t=null
return function(){if(t===null)t=A.hF(a).prototype
return t}}var x=0
function tearOffParameters(a,b,c,d,e,f,g,h,i,j){if(typeof h=="number"){h+=x}return{co:a,iS:b,iI:c,rC:d,dV:e,cs:f,fs:g,fT:h,aI:i||0,nDA:j}}function installStaticTearOff(a,b,c,d,e,f,g,h){var t=tearOffParameters(a,true,false,c,d,e,f,g,h,false)
var s=staticTearOffGetter(t)
a[b]=s}function installInstanceTearOff(a,b,c,d,e,f,g,h,i,j){c=!!c
var t=tearOffParameters(a,false,c,d,e,f,g,h,i,!!j)
var s=instanceTearOffGetter(c,t)
a[b]=s}function setOrUpdateInterceptorsByTag(a){var t=v.interceptorsByTag
if(!t){v.interceptorsByTag=a
return}copyProperties(a,t)}function setOrUpdateLeafTags(a){var t=v.leafTags
if(!t){v.leafTags=a
return}copyProperties(a,t)}function updateTypes(a){var t=v.types
var s=t.length
t.push.apply(t,a)
return s}function updateHolder(a,b){copyProperties(b,a)
return a}var hunkHelpers=function(){var t=function(a,b,c,d,e){return function(f,g,h,i){return installInstanceTearOff(f,g,a,b,c,d,[h],i,e,false)}},s=function(a,b,c,d){return function(e,f,g,h){return installStaticTearOff(e,f,a,b,c,[g],h,d)}}
return{inherit:inherit,inheritMany:inheritMany,mixin:mixinEasy,mixinHard:mixinHard,installStaticTearOff:installStaticTearOff,installInstanceTearOff:installInstanceTearOff,_instance_0u:t(0,0,null,["$0"],0),_instance_1u:t(0,1,null,["$1"],0),_instance_2u:t(0,2,null,["$2"],0),_instance_0i:t(1,0,null,["$0"],0),_instance_1i:t(1,1,null,["$1"],0),_instance_2i:t(1,2,null,["$2"],0),_static_0:s(0,null,["$0"],0),_static_1:s(1,null,["$1"],0),_static_2:s(2,null,["$2"],0),makeConstList:makeConstList,lazy:lazy,lazyFinal:lazyFinal,updateHolder:updateHolder,convertToFastObject:convertToFastObject,updateTypes:updateTypes,setOrUpdateInterceptorsByTag:setOrUpdateInterceptorsByTag,setOrUpdateLeafTags:setOrUpdateLeafTags}}()
function initializeDeferredHunk(a){x=v.types.length
a(hunkHelpers,v,w,$)}var J={
ka(a,b){if(a<0||a>4294967295)throw A.j(A.T(a,0,4294967295,"length",null))
return J.kb(new Array(a),b)},
i7(a,b){if(a<0)throw A.j(A.di("Length must be a non-negative integer: "+a))
return A.a(new Array(a),b.i("p<0>"))},
kb(a,b){var t=A.a(a,b.i("p<0>"))
t.$flags=1
return t},
kc(a,b){var t=u.U
return J.cs(t.a(a),t.a(b))},
i8(a){if(a<256)switch(a){case 9:case 10:case 11:case 12:case 13:case 32:case 133:case 160:return!0
default:return!1}switch(a){case 5760:case 8192:case 8193:case 8194:case 8195:case 8196:case 8197:case 8198:case 8199:case 8200:case 8201:case 8202:case 8232:case 8233:case 8239:case 8287:case 12288:case 65279:return!0
default:return!1}},
kd(a,b){var t,s
for(t=a.length;b<t;){s=a.charCodeAt(b)
if(s!==32&&s!==13&&!J.i8(s))break;++b}return b},
i9(a,b){var t,s,r
for(t=a.length;b>0;b=s){s=b-1
if(!(s<t))return A.i(a,s)
r=a.charCodeAt(s)
if(r!==32&&r!==13&&!J.i8(r))break}return b},
X(a){if(typeof a=="number"){if(Math.floor(a)==a)return J.bR.prototype
return J.cG.prototype}if(typeof a=="string")return J.aH.prototype
if(a==null)return J.bS.prototype
if(typeof a=="boolean")return J.cF.prototype
if(Array.isArray(a))return J.p.prototype
if(typeof a=="function")return J.bT.prototype
if(typeof a=="object"){if(a instanceof A.t){return a}else{return J.bx.prototype}}if(!(a instanceof A.t))return J.aO.prototype
return a},
an(a){if(a==null)return a
if(Array.isArray(a))return J.p.prototype
if(!(a instanceof A.t))return J.aO.prototype
return a},
Q(a){if(typeof a=="string")return J.aH.prototype
if(a==null)return a
if(Array.isArray(a))return J.p.prototype
if(!(a instanceof A.t))return J.aO.prototype
return a},
md(a){if(typeof a=="number")return J.bv.prototype
if(typeof a=="string")return J.aH.prototype
if(a==null)return a
if(!(a instanceof A.t))return J.aO.prototype
return a},
da(a){if(typeof a=="string")return J.aH.prototype
if(a==null)return a
if(!(a instanceof A.t))return J.aO.prototype
return a},
P(a,b){if(a==null)return b==null
if(typeof a!="object")return b!=null&&a===b
return J.X(a).v(a,b)},
hT(a,b){if(typeof b==="number")if(Array.isArray(a)||typeof a=="string")if(b>>>0===b&&b<a.length)return a[b]
return J.Q(a).h(a,b)},
jM(a,b,c){return J.an(a).j(a,b,c)},
hf(a,b){return J.an(a).p(a,b)},
hg(a,b){return J.da(a).Z(a,b)},
jN(a,b,c){return J.da(a).ar(a,b,c)},
bs(a,b){return J.an(a).A(a,b)},
Y(a,b){return J.an(a).au(a,b)},
cs(a,b){return J.md(a).O(a,b)},
hU(a,b){return J.an(a).P(a,b)},
dg(a){return J.an(a).gF(a)},
ap(a){return J.X(a).gN(a)},
ai(a){return J.Q(a).gB(a)},
dh(a){return J.Q(a).gL(a)},
z(a){return J.an(a).gt(a)},
a0(a){return J.Q(a).gq(a)},
jO(a){return J.X(a).gac(a)},
jP(a,b,c){return J.an(a).ah(a,b,c)},
jQ(a,b,c){return J.da(a).az(a,b,c)},
jR(a,b){return J.Q(a).sq(a,b)},
hV(a,b){return J.an(a).W(a,b)},
aT(a){return J.X(a).u(a)},
hW(a,b){return J.an(a).aZ(a,b)},
cD:function cD(){},
cF:function cF(){},
bS:function bS(){},
bx:function bx(){},
aV:function aV(){},
e7:function e7(){},
aO:function aO(){},
bT:function bT(){},
p:function p(a){this.$ti=a},
cE:function cE(){},
dF:function dF(a){this.$ti=a},
b_:function b_(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
bv:function bv(){},
bR:function bR(){},
cG:function cG(){},
aH:function aH(){}},A={hl:function hl(){},
hh(a,b,c){if(u.Q.b(a))return new A.c8(a,b.i("@<0>").E(c).i("c8<1,2>"))
return new A.b0(a,b.i("@<0>").E(c).i("b0<1,2>"))},
ib(a){return new A.cJ("Field '"+a+"' has been assigned during initialization.")},
aL(a,b){a=a+b&536870911
a=a+((a&524287)<<10)&536870911
return a^a>>>6},
el(a){a=a+((a&67108863)<<3)&536870911
a^=a>>>11
return a+((a&16383)<<15)&536870911},
j_(a,b,c){return a},
hK(a){var t,s
for(t=$.ae.length,s=0;s<t;++s)if(a===$.ae[s])return!0
return!1},
c3(a,b,c,d){A.hr(b,"start")
if(c!=null){A.hr(c,"end")
if(b>c)A.ay(A.T(b,0,c,"start",null))}return new A.c2(a,b,c,d.i("c2<0>"))},
dO(a,b,c,d){if(u.Q.b(a))return new A.bP(a,b,c.i("@<0>").E(d).i("bP<1,2>"))
return new A.b7(a,b,c.i("@<0>").E(d).i("b7<1,2>"))},
i4(a,b,c){if(u.Q.b(a))return new A.bO(a,b,c.i("bO<0>"))
return new A.b3(a,b,c.i("b3<0>"))},
aj(){return new A.bB("No element")},
k8(){return new A.bB("Too many elements")},
cV(a,b,c,d,e){if(c-b<=32)A.kp(a,b,c,d,e)
else A.ko(a,b,c,d,e)},
kp(a,b,c,d,e){var t,s,r,q,p,o,n,m,l
for(t=b+1,s=a.$ti,r=s.y[1],q=a.a,s=s.c,p=J.Q(q);t<=c;++t){o=r.a(p.h(q,t))
n=t
for(;;){if(n>b){m=d.$2(r.a(p.h(q,n-1)),o)
if(typeof m!=="number")return m.Y()
m=m>0}else m=!1
if(!m)break
l=n-1
p.j(q,n,s.a(r.a(r.a(p.h(q,l)))))
n=l}p.j(q,n,s.a(r.a(o)))}},
ko(a5,a6,a7,a8,a9){var t,s,r,q,p,o,n,m,l,k=B.d.aq(a7-a6+1,6),j=a6+k,i=a7-k,h=B.d.aq(a6+a7,2),g=h-k,f=h+k,e=a5.a,d=J.Q(e),c=a5.$ti,b=c.y[1],a=b.a(d.h(e,j)),a0=b.a(d.h(e,g)),a1=b.a(d.h(e,h)),a2=b.a(d.h(e,f)),a3=b.a(d.h(e,i)),a4=a8.$2(a,a0)
if(typeof a4!=="number")return a4.Y()
if(a4>0){t=a0
a0=a
a=t}a4=a8.$2(a2,a3)
if(typeof a4!=="number")return a4.Y()
if(a4>0){t=a3
a3=a2
a2=t}a4=a8.$2(a,a1)
if(typeof a4!=="number")return a4.Y()
if(a4>0){t=a1
a1=a
a=t}a4=a8.$2(a0,a1)
if(typeof a4!=="number")return a4.Y()
if(a4>0){t=a1
a1=a0
a0=t}a4=a8.$2(a,a2)
if(typeof a4!=="number")return a4.Y()
if(a4>0){t=a2
a2=a
a=t}a4=a8.$2(a1,a2)
if(typeof a4!=="number")return a4.Y()
if(a4>0){t=a2
a2=a1
a1=t}a4=a8.$2(a0,a3)
if(typeof a4!=="number")return a4.Y()
if(a4>0){t=a3
a3=a0
a0=t}a4=a8.$2(a0,a1)
if(typeof a4!=="number")return a4.Y()
if(a4>0){t=a1
a1=a0
a0=t}a4=a8.$2(a2,a3)
if(typeof a4!=="number")return a4.Y()
if(a4>0){t=a3
a3=a2
a2=t}c=c.c
d.j(e,j,c.a(b.a(a)))
d.j(e,h,c.a(b.a(a1)))
d.j(e,i,c.a(b.a(a3)))
d.j(e,g,c.a(b.a(b.a(d.h(e,a6)))))
d.j(e,f,c.a(b.a(b.a(d.h(e,a7)))))
s=a6+1
r=a7-1
q=J.P(a8.$2(a0,a2),0)
if(q)for(p=s;p<=r;++p){o=b.a(d.h(e,p))
n=a8.$2(o,a0)
if(n===0)continue
if(n<0){if(p!==s){d.j(e,p,c.a(b.a(b.a(d.h(e,s)))))
d.j(e,s,c.a(b.a(o)))}++s}else for(;;){n=a8.$2(b.a(d.h(e,r)),a0)
if(n>0){--r
continue}else{m=r-1
if(n<0){d.j(e,p,c.a(b.a(b.a(d.h(e,s)))))
l=s+1
d.j(e,s,c.a(b.a(b.a(d.h(e,r)))))
d.j(e,r,c.a(b.a(o)))
r=m
s=l
break}else{d.j(e,p,c.a(b.a(b.a(d.h(e,r)))))
d.j(e,r,c.a(b.a(o)))
r=m
break}}}}else for(p=s;p<=r;++p){o=b.a(d.h(e,p))
if(a8.$2(o,a0)<0){if(p!==s){d.j(e,p,c.a(b.a(b.a(d.h(e,s)))))
d.j(e,s,c.a(b.a(o)))}++s}else if(a8.$2(o,a2)>0)for(;;)if(a8.$2(b.a(d.h(e,r)),a2)>0){--r
if(r<p)break
continue}else{m=r-1
if(a8.$2(b.a(d.h(e,r)),a0)<0){d.j(e,p,c.a(b.a(b.a(d.h(e,s)))))
l=s+1
d.j(e,s,c.a(b.a(b.a(d.h(e,r)))))
d.j(e,r,c.a(b.a(o)))
s=l}else{d.j(e,p,c.a(b.a(b.a(d.h(e,r)))))
d.j(e,r,c.a(b.a(o)))}r=m
break}}a4=s-1
d.j(e,a6,c.a(b.a(b.a(d.h(e,a4)))))
d.j(e,a4,c.a(b.a(a0)))
a4=r+1
d.j(e,a7,c.a(b.a(b.a(d.h(e,a4)))))
d.j(e,a4,c.a(b.a(a2)))
A.cV(a5,a6,s-2,a8,a9)
A.cV(a5,r+2,a7,a8,a9)
if(q)return
if(s<j&&r>i){while(J.P(a8.$2(b.a(d.h(e,s)),a0),0))++s
while(J.P(a8.$2(b.a(d.h(e,r)),a2),0))--r
for(p=s;p<=r;++p){o=b.a(d.h(e,p))
if(a8.$2(o,a0)===0){if(p!==s){d.j(e,p,c.a(b.a(b.a(d.h(e,s)))))
d.j(e,s,c.a(b.a(o)))}++s}else if(a8.$2(o,a2)===0)for(;;)if(a8.$2(b.a(d.h(e,r)),a2)===0){--r
if(r<p)break
continue}else{m=r-1
if(a8.$2(b.a(d.h(e,r)),a0)<0){d.j(e,p,c.a(b.a(b.a(d.h(e,s)))))
l=s+1
d.j(e,s,c.a(b.a(b.a(d.h(e,r)))))
d.j(e,r,c.a(b.a(o)))
s=l}else{d.j(e,p,c.a(b.a(b.a(d.h(e,r)))))
d.j(e,r,c.a(b.a(o)))}r=m
break}}A.cV(a5,s,r,a8,a9)}else A.cV(a5,s,r,a8,a9)},
aX:function aX(){},
bL:function bL(a,b){this.a=a
this.$ti=b},
b0:function b0(a,b){this.a=a
this.$ti=b},
c8:function c8(a,b){this.a=a
this.$ti=b},
c7:function c7(){},
eq:function eq(a,b){this.a=a
this.b=b},
aB:function aB(a,b){this.a=a
this.$ti=b},
b1:function b1(a,b){this.a=a
this.$ti=b},
dk:function dk(a,b){this.a=a
this.b=b},
dj:function dj(a){this.a=a},
cJ:function cJ(a){this.a=a},
ek:function ek(){},
x:function x(){},
M:function M(){},
c2:function c2(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.$ti=d},
K:function K(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
b7:function b7(a,b,c){this.a=a
this.b=b
this.$ti=c},
bP:function bP(a,b,c){this.a=a
this.b=b
this.$ti=c},
b8:function b8(a,b,c){var _=this
_.a=null
_.b=a
_.c=b
_.$ti=c},
L:function L(a,b,c){this.a=a
this.b=b
this.$ti=c},
W:function W(a,b,c){this.a=a
this.b=b
this.$ti=c},
c6:function c6(a,b,c){this.a=a
this.b=b
this.$ti=c},
am:function am(a,b){this.a=a
this.$ti=b},
be:function be(a,b){this.a=a
this.$ti=b},
b3:function b3(a,b,c){this.a=a
this.b=b
this.$ti=c},
bO:function bO(a,b,c){this.a=a
this.b=b
this.$ti=c},
aG:function aG(a,b,c){var _=this
_.a=a
_.b=b
_.c=-1
_.$ti=c},
c_:function c_(a,b){this.a=a
this.$ti=b},
cl:function cl(){},
k0(){throw A.j(A.cZ("Cannot modify unmodifiable Map"))},
k1(){throw A.j(A.cZ("Cannot modify constant Set"))},
jh(a){var t=A.jg(a)
if(t!=null)return t
return"minified:"+a},
c(a){var t
if(typeof a=="string")return a
if(typeof a=="number"){if(a!==0)return""+a}else if(!0===a)return"true"
else if(!1===a)return"false"
else if(a==null)return"null"
t=J.aT(a)
return t},
cO(a){var t,s=$.ii
if(s==null)s=$.ii=Symbol("identityHashCode")
t=a[s]
if(t==null){t=Math.random()*0x3fffffff|0
a[s]=t}return t},
av(a,b){var t,s=/^\s*[+-]?((0x[a-f0-9]+)|(\d+)|([a-z0-9]+))\s*$/i.exec(a)
if(s==null)return null
if(3>=s.length)return A.i(s,3)
t=s[3]
if(t!=null)return parseInt(a,10)
if(s[2]!=null)return parseInt(a,16)
return null},
cQ(a){var t,s
if(!/^\s*[+-]?(?:Infinity|NaN|(?:\.\d+|\d+(?:\.\d*)?)(?:[eE][+-]?\d+)?)\s*$/.test(a))return null
t=parseFloat(a)
if(isNaN(t)){s=B.a.l(a)
if(s==="NaN"||s==="+NaN"||s==="-NaN")return t
return null}return t},
cP(a){var t,s,r,q
if(a instanceof A.t)return A.ad(A.db(a),null)
t=J.X(a)
if(t===B.aA||t===B.aB||u.ak.b(a)){s=B.am(a)
if(s!=="Object"&&s!=="")return s
r=a.constructor
if(typeof r=="function"){q=r.name
if(typeof q=="string"&&q!=="Object"&&q!=="")return q}}return A.ad(A.db(a),null)},
iq(a){var t,s,r
if(a==null||typeof a=="number"||A.eZ(a))return J.aT(a)
if(typeof a=="string")return JSON.stringify(a)
if(a instanceof A.aU)return a.u(0)
if(a instanceof A.ac)return a.bd(!0)
t=$.jK()
for(s=0;s<1;++s){r=t[s].cj(a)
if(r!=null)return r}return"Instance of '"+A.cP(a)+"'"},
S(a){var t
if(0<=a){if(a<=65535)return String.fromCharCode(a)
if(a<=1114111){t=a-65536
return String.fromCharCode((B.d.bc(t,10)|55296)>>>0,t&1023|56320)}}throw A.j(A.T(a,0,1114111,null,null))},
kl(a,b,c,d,e,f,g,h,i){var t,s,r,q=b-1
if(0<=a&&a<100){a+=400
q-=4800}t=B.d.bx(h,1000)
g+=B.d.aq(h-t,1000)
s=i?Date.UTC(a,q,c,d,e,f,g):new Date(a,q,c,d,e,f,g).valueOf()
r=!0
if(!isNaN(s))if(!(s<-864e13))if(!(s>864e13))r=s===864e13&&t!==0
if(r)return null
return s},
ab(a){if(a.date===void 0)a.date=new Date(a.a)
return a.date},
cN(a){return a.c?A.ab(a).getUTCFullYear()+0:A.ab(a).getFullYear()+0},
io(a){return a.c?A.ab(a).getUTCMonth()+1:A.ab(a).getMonth()+1},
ij(a){return a.c?A.ab(a).getUTCDate()+0:A.ab(a).getDate()+0},
ik(a){return a.c?A.ab(a).getUTCHours()+0:A.ab(a).getHours()+0},
im(a){return a.c?A.ab(a).getUTCMinutes()+0:A.ab(a).getMinutes()+0},
ip(a){return a.c?A.ab(a).getUTCSeconds()+0:A.ab(a).getSeconds()+0},
il(a){return a.c?A.ab(a).getUTCMilliseconds()+0:A.ab(a).getMilliseconds()+0},
i(a,b){if(a==null)J.a0(a)
throw A.j(A.hI(a,b))},
hI(a,b){var t,s="index"
if(!A.iQ(b))return new A.aA(!0,b,s,null)
t=J.a0(a)
if(b<0||b>=t)return A.hi(b,t,a,s)
return A.e8(b,s)},
lR(a){return new A.aA(!0,a,null,null)},
j(a){return A.V(a,new Error())},
V(a,b){var t
if(a==null)a=new A.c4()
b.dartException=a
t=A.mO
if("defineProperty" in Object){Object.defineProperty(b,"message",{get:t})
b.name=""}else b.toString=t
return b},
mO(){return J.aT(this.dartException)},
ay(a,b){throw A.V(a,b==null?new Error():b)},
bK(a,b,c){var t
if(b==null)b=0
if(c==null)c=0
t=Error()
A.ay(A.l0(a,b,c),t)},
l0(a,b,c){var t,s,r,q,p,o,n,m,l
if(typeof b=="string")t=b
else{s="[]=;add;removeWhere;retainWhere;removeRange;setRange;setInt8;setInt16;setInt32;setUint8;setUint16;setUint32;setFloat32;setFloat64".split(";")
r=s.length
q=b
if(q>r){c=q/r|0
q%=r}t=s[q]}p=typeof c=="string"?c:"modify;remove from;add to".split(";")[c]
o=u.j.b(a)?"list":"ByteData"
n=a.$flags|0
m="a "
if((n&4)!==0)l="constant "
else if((n&2)!==0){l="unmodifiable "
m="an "}else l=(n&1)!==0?"fixed-length ":""
return new A.c5("'"+t+"': Cannot "+p+" "+m+l+o)},
o(a){throw A.j(A.N(a))},
aN(a){var t,s,r,q,p,o
a=A.bq(a.replace(String({}),"$receiver$"))
t=a.match(/\\\$[a-zA-Z]+\\\$/g)
if(t==null)t=A.a([],u.s)
s=t.indexOf("\\$arguments\\$")
r=t.indexOf("\\$argumentsExpr\\$")
q=t.indexOf("\\$expr\\$")
p=t.indexOf("\\$method\\$")
o=t.indexOf("\\$receiver\\$")
return new A.eo(a.replace(new RegExp("\\\\\\$arguments\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$argumentsExpr\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$expr\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$method\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$receiver\\\\\\$","g"),"((?:x|[^x])*)"),s,r,q,p,o)},
ep(a){return function($expr$){var $argumentsExpr$="$arguments$"
try{$expr$.$method$($argumentsExpr$)}catch(t){return t.message}}(a)},
iv(a){return function($expr$){try{$expr$.$method$}catch(t){return t.message}}(a)},
hm(a,b){var t=b==null,s=t?null:b.method
return new A.cH(a,s,t?null:b.receiver)},
dd(a){if(a==null)return new A.e2(a)
if(typeof a!=="object")return a
if("dartException" in a)return A.br(a,a.dartException)
return A.lO(a)},
br(a,b){if(u.bU.b(b))if(b.$thrownJsError==null)b.$thrownJsError=a
return b},
lO(a){var t,s,r,q,p,o,n,m,l,k,j,i,h
if(!("message" in a))return a
t=a.message
if("number" in a&&typeof a.number=="number"){s=a.number
r=s&65535
if((B.d.bc(s,16)&8191)===10)switch(r){case 438:return A.br(a,A.hm(A.c(t)+" (Error "+r+")",null))
case 445:case 5007:A.c(t)
return A.br(a,new A.bX())}}if(a instanceof TypeError){q=$.jv()
p=$.jw()
o=$.jx()
n=$.jy()
m=$.jB()
l=$.jC()
k=$.jA()
$.jz()
j=$.jE()
i=$.jD()
h=q.a0(t)
if(h!=null)return A.br(a,A.hm(A.q(t),h))
else{h=p.a0(t)
if(h!=null){h.method="call"
return A.br(a,A.hm(A.q(t),h))}else if(o.a0(t)!=null||n.a0(t)!=null||m.a0(t)!=null||l.a0(t)!=null||k.a0(t)!=null||n.a0(t)!=null||j.a0(t)!=null||i.a0(t)!=null){A.q(t)
return A.br(a,new A.bX())}}return A.br(a,new A.cY(typeof t=="string"?t:""))}if(a instanceof RangeError){if(typeof t=="string"&&t.indexOf("call stack")!==-1)return new A.c1()
t=function(b){try{return String(b)}catch(g){}return null}(a)
return A.br(a,new A.aA(!1,null,null,typeof t=="string"?t.replace(/^RangeError:\s*/,""):t))}if(typeof InternalError=="function"&&a instanceof InternalError)if(typeof t=="string"&&t==="too much recursion")return new A.c1()
return a},
mf(a){var t
if(a==null)return new A.d6(a)
t=a.$cachedTrace
if(t!=null)return t
t=new A.d6(a)
if(typeof a==="object")a.$cachedTrace=t
return t},
j9(a){if(a==null)return J.ap(a)
if(typeof a=="object")return A.cO(a)
return J.ap(a)},
m8(a,b){var t,s,r,q=a.length
for(t=0;t<q;t=r){s=t+1
r=s+1
b.j(0,a[t],a[s])}return b},
m9(a,b){var t,s=a.length
for(t=0;t<s;++t)b.p(0,a[t])
return b},
le(a,b,c,d,e,f){u.Z.a(a)
switch(A.aw(b)){case 0:return a.$0()
case 1:return a.$1(c)
case 2:return a.$2(c,d)
case 3:return a.$3(c,d,e)
case 4:return a.$4(c,d,e,f)}throw A.j(new A.er("Unsupported number of arguments for wrapped closure"))},
m_(a,b){var t=a.$identity
if(!!t)return t
t=A.m0(a,b)
a.$identity=t
return t},
m0(a,b){var t
switch(b){case 0:t=a.$0
break
case 1:t=a.$1
break
case 2:t=a.$2
break
case 3:t=a.$3
break
case 4:t=a.$4
break
default:t=null}if(t!=null)return t.bind(a)
return function(c,d,e){return function(f,g,h,i){return e(c,d,f,g,h,i)}}(a,b,A.le)},
k_(a1){var t,s,r,q,p,o,n,m,l,k,j=a1.co,i=a1.iS,h=a1.iI,g=a1.nDA,f=a1.aI,e=a1.fs,d=a1.cs,c=e[0],b=d[0],a=j[c],a0=a1.fT
a0.toString
t=i?Object.create(new A.cW().constructor.prototype):Object.create(new A.bt(null,null).constructor.prototype)
t.$initialize=t.constructor
s=i?function static_tear_off(){this.$initialize()}:function tear_off(a2,a3){this.$initialize(a2,a3)}
t.constructor=s
s.prototype=t
t.$_name=c
t.$_target=a
r=!i
if(r)q=A.i0(c,a,h,g)
else{t.$static_name=c
q=a}t.$S=A.jW(a0,i,h)
t[b]=q
for(p=q,o=1;o<e.length;++o){n=e[o]
if(typeof n=="string"){m=j[n]
l=n
n=m}else l=""
k=d[o]
if(k!=null){if(r)n=A.i0(l,n,h,g)
t[k]=n}if(o===f)p=n}t.$C=p
t.$R=a1.rC
t.$D=a1.dV
return s},
jW(a,b,c){if(typeof a=="number")return a
if(typeof a=="string"){if(b)throw A.j("Cannot compute signature for static tearoff.")
return function(d,e){return function(){return e(this,d)}}(a,A.jT)}throw A.j("Error in functionType of tearoff")},
jX(a,b,c,d){var t=A.i_
switch(b?-1:a){case 0:return function(e,f){return function(){return f(this)[e]()}}(c,t)
case 1:return function(e,f){return function(g){return f(this)[e](g)}}(c,t)
case 2:return function(e,f){return function(g,h){return f(this)[e](g,h)}}(c,t)
case 3:return function(e,f){return function(g,h,i){return f(this)[e](g,h,i)}}(c,t)
case 4:return function(e,f){return function(g,h,i,j){return f(this)[e](g,h,i,j)}}(c,t)
case 5:return function(e,f){return function(g,h,i,j,k){return f(this)[e](g,h,i,j,k)}}(c,t)
default:return function(e,f){return function(){return e.apply(f(this),arguments)}}(d,t)}},
i0(a,b,c,d){if(c)return A.jZ(a,b,d)
return A.jX(b.length,d,a,b)},
jY(a,b,c,d){var t=A.i_,s=A.jU
switch(b?-1:a){case 0:throw A.j(new A.cT("Intercepted function with no arguments."))
case 1:return function(e,f,g){return function(){return f(this)[e](g(this))}}(c,s,t)
case 2:return function(e,f,g){return function(h){return f(this)[e](g(this),h)}}(c,s,t)
case 3:return function(e,f,g){return function(h,i){return f(this)[e](g(this),h,i)}}(c,s,t)
case 4:return function(e,f,g){return function(h,i,j){return f(this)[e](g(this),h,i,j)}}(c,s,t)
case 5:return function(e,f,g){return function(h,i,j,k){return f(this)[e](g(this),h,i,j,k)}}(c,s,t)
case 6:return function(e,f,g){return function(h,i,j,k,l){return f(this)[e](g(this),h,i,j,k,l)}}(c,s,t)
default:return function(e,f,g){return function(){var r=[g(this)]
Array.prototype.push.apply(r,arguments)
return e.apply(f(this),r)}}(d,s,t)}},
jZ(a,b,c){var t,s
if($.hY==null)$.hY=A.hX("interceptor")
if($.hZ==null)$.hZ=A.hX("receiver")
t=b.length
s=A.jY(t,c,a,b)
return s},
hF(a){return A.k_(a)},
jT(a,b){return A.ck(v.typeUniverse,A.db(a.a),b)},
i_(a){return a.a},
jU(a){return a.b},
hX(a){var t,s,r,q=new A.bt("receiver","interceptor"),p=Object.getOwnPropertyNames(q)
p.$flags=1
t=p
for(p=t.length,s=0;s<p;++s){r=t[s]
if(q[r]===a)return r}throw A.j(A.di("Field name "+a+" not found."))},
j6(a){return v.getIsolateTag(a)},
kE(a,b){var t,s
for(t=0;t<a.length;++t){s=a[t]
if(!(t<b.length))return A.i(b,t)
if(!J.P(s,b[t]))return!1}return!0},
m4(a,b){var t=b.length,s=v.rttc[""+t+";"+a]
if(s==null)return null
if(t===0)return s
if(t===s.length)return s.apply(null,b)
return s(b)},
hk(a,b,c,d,e,f){var t=b?"m":"",s=c?"":"i",r=d?"u":"",q=e?"s":"",p=function(g,h){try{return new RegExp(g,h)}catch(o){return o}}(a,t+s+r+q+f)
if(p instanceof RegExp)return p
throw A.j(A.cB("Illegal RegExp pattern ("+String(p)+")",a))},
h5(a,b,c){var t
if(typeof b=="string")return a.indexOf(b,c)>=0
else if(b instanceof A.aI){t=B.a.K(a,c)
return b.b.test(t)}else return!J.hg(b,B.a.K(a,c)).gB(0)},
hJ(a){if(a.indexOf("$",0)>=0)return a.replace(/\$/g,"$$$$")
return a},
mF(a,b,c,d){var t=b.aL(a,d)
if(t==null)return a
return A.hO(a,t.b.index,t.ga8(),c)},
bq(a){if(/[[\]{}()*+?.\\^$|]/.test(a))return a.replace(/[[\]{}()*+?.\\^$|]/g,"\\$&")
return a},
F(a,b,c){var t
if(typeof b=="string")return A.mE(a,b,c)
if(b instanceof A.aI){t=b.gb9()
t.lastIndex=0
return a.replace(t,A.hJ(c))}return A.mD(a,b,c)},
mD(a,b,c){var t,s,r,q
for(t=J.hg(b,a),t=t.gt(t),s=0,r="";t.k();){q=t.gn()
r=r+a.substring(s,q.ga4())+c
s=q.ga8()}t=r+a.substring(s)
return t.charCodeAt(0)==0?t:t},
mE(a,b,c){var t,s,r
if(b===""){if(a==="")return c
t=a.length
for(s=c,r=0;r<t;++r)s=s+a[r]+c
return s.charCodeAt(0)==0?s:s}if(a.indexOf(b,0)<0)return a
if(a.length<500||c.indexOf("$",0)>=0)return a.split(b).join(c)
return a.replace(new RegExp(A.bq(b),"g"),A.hJ(c))},
ls(a){var t=a.h(0,0)
t.toString
return t},
iV(a){return a},
ao(a,b,c,d){var t,s,r,q,p,o,n
if(c==null)c=A.lq()
for(t=b.Z(0,a),t=new A.bf(t.a,t.b,t.c),s=u.F,r=0,q="";t.k();){p=t.d
if(p==null)p=s.a(p)
o=p.b
n=o.index
q=q+A.c(A.iV(B.a.D(a,r,n)))+A.c(c.$1(p))
r=n+o[0].length}t=q+A.c(A.iV(B.a.K(a,r)))
return t.charCodeAt(0)==0?t:t},
jc(a,b,c,d){var t,s,r,q,p,o
if(typeof b=="string"){t=a.indexOf(b,d)
if(t<0)return a
return A.hO(a,t,t+b.length,c)}if(b instanceof A.aI)return d===0?a.replace(b.b,A.hJ(c)):A.mF(a,b,c,d)
s=J.jN(b,a,d)
r=s.gt(s)
if(!r.k())return a
q=r.gn()
s=q.ga4()
p=q.ga8()
o=A.ir(s,p,a.length)
return A.hO(a,s,o,c)},
hO(a,b,c,d){return a.substring(0,b)+d+a.substring(c)},
d:function d(a,b){this.a=a
this.b=b},
cb:function cb(a,b){this.a=a
this.b=b},
cc:function cc(a,b,c){this.a=a
this.b=b
this.c=c},
cd:function cd(a,b,c){this.a=a
this.b=b
this.c=c},
ce:function ce(a){this.a=a},
bM:function bM(){},
dn:function dn(a,b,c){this.a=a
this.b=b
this.c=c},
H:function H(a,b,c){this.a=a
this.b=b
this.$ti=c},
bg:function bg(a,b){this.a=a
this.$ti=b},
bh:function bh(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
bN:function bN(){},
I:function I(a,b,c){this.a=a
this.b=b
this.$ti=c},
c0:function c0(){},
eo:function eo(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
bX:function bX(){},
cH:function cH(a,b,c){this.a=a
this.b=b
this.c=c},
cY:function cY(a){this.a=a},
e2:function e2(a){this.a=a},
d6:function d6(a){this.a=a
this.b=null},
aU:function aU(){},
cv:function cv(){},
cw:function cw(){},
cX:function cX(){},
cW:function cW(){},
bt:function bt(a,b){this.a=a
this.b=b},
cT:function cT(a){this.a=a},
aJ:function aJ(a){var _=this
_.a=0
_.f=_.e=_.d=_.c=_.b=null
_.r=0
_.$ti=a},
dG:function dG(a){this.a=a},
dK:function dK(a,b){var _=this
_.a=a
_.b=b
_.d=_.c=null},
b6:function b6(a,b){this.a=a
this.$ti=b},
b5:function b5(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=null
_.$ti=d},
ak:function ak(a,b){this.a=a
this.$ti=b},
a9:function a9(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=null
_.$ti=d},
a2:function a2(a,b){this.a=a
this.$ti=b},
b4:function b4(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=null
_.$ti=d},
ac:function ac(){},
bk:function bk(){},
bl:function bl(){},
bE:function bE(){},
aI:function aI(a,b){var _=this
_.a=a
_.b=b
_.e=_.d=_.c=null},
bD:function bD(a){this.b=a},
d_:function d_(a,b,c){this.a=a
this.b=b
this.c=c},
bf:function bf(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=null},
bC:function bC(a,b){this.a=a
this.c=b},
d7:function d7(a,b,c){this.a=a
this.b=b
this.c=c},
d8:function d8(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=null},
hs(a,b){var t=b.c
return t==null?b.c=A.ci(a,"i3",[b.x]):t},
is(a){var t=a.w
if(t===6||t===7)return A.is(a.x)
return t===11||t===12},
kn(a){return a.as},
mr(a,b){var t,s=b.length
for(t=0;t<s;++t)if(!a[t].b(b[t]))return!1
return!0},
U(a){return A.ez(v.typeUniverse,a,!1)},
bn(a0,a1,a2,a3){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a=a1.w
switch(a){case 5:case 1:case 2:case 3:case 4:return a1
case 6:t=a1.x
s=A.bn(a0,t,a2,a3)
if(s===t)return a1
return A.iD(a0,s,!0)
case 7:t=a1.x
s=A.bn(a0,t,a2,a3)
if(s===t)return a1
return A.iC(a0,s,!0)
case 8:r=a1.y
q=A.bG(a0,r,a2,a3)
if(q===r)return a1
return A.ci(a0,a1.x,q)
case 9:p=a1.x
o=A.bn(a0,p,a2,a3)
n=a1.y
m=A.bG(a0,n,a2,a3)
if(o===p&&m===n)return a1
return A.hv(a0,o,m)
case 10:l=a1.x
k=a1.y
j=A.bG(a0,k,a2,a3)
if(j===k)return a1
return A.iE(a0,l,j)
case 11:i=a1.x
h=A.bn(a0,i,a2,a3)
g=a1.y
f=A.lI(a0,g,a2,a3)
if(h===i&&f===g)return a1
return A.iB(a0,h,f)
case 12:e=a1.y
a3+=e.length
d=A.bG(a0,e,a2,a3)
p=a1.x
o=A.bn(a0,p,a2,a3)
if(d===e&&o===p)return a1
return A.hw(a0,o,d,!0)
case 13:c=a1.x
if(c<a3)return a1
b=a2[c-a3]
if(b==null)return a1
return b
default:throw A.j(A.cu("Attempted to substitute unexpected RTI kind "+a))}},
bG(a,b,c,d){var t,s,r,q,p=b.length,o=A.eA(p)
for(t=!1,s=0;s<p;++s){r=b[s]
q=A.bn(a,r,c,d)
if(q!==r)t=!0
o[s]=q}return t?o:b},
lJ(a,b,c,d){var t,s,r,q,p,o,n=b.length,m=A.eA(n)
for(t=!1,s=0;s<n;s+=3){r=b[s]
q=b[s+1]
p=b[s+2]
o=A.bn(a,p,c,d)
if(o!==p)t=!0
m.splice(s,3,r,q,o)}return t?m:b},
lI(a,b,c,d){var t,s=b.a,r=A.bG(a,s,c,d),q=b.b,p=A.bG(a,q,c,d),o=b.c,n=A.lJ(a,o,c,d)
if(r===s&&p===q&&n===o)return b
t=new A.d2()
t.a=r
t.b=p
t.c=n
return t},
a(a,b){a[v.arrayRti]=b
return a},
j1(a){var t=a.$S
if(t!=null){if(typeof t=="number")return A.mg(t)
return a.$S()}return null},
mh(a,b){var t
if(A.is(b))if(a instanceof A.aU){t=A.j1(a)
if(t!=null)return t}return A.db(a)},
db(a){if(a instanceof A.t)return A.n(a)
if(Array.isArray(a))return A.B(a)
return A.hz(J.X(a))},
B(a){var t=a[v.arrayRti],s=u.n
if(t==null)return s
if(t.constructor!==s.constructor)return s
return t},
n(a){var t=a.$ti
return t!=null?t:A.hz(a)},
hz(a){var t=a.constructor,s=t.$ccache
if(s!=null)return s
return A.lc(a,t)},
lc(a,b){var t=a instanceof A.aU?Object.getPrototypeOf(Object.getPrototypeOf(a)).constructor:b,s=A.kM(v.typeUniverse,t.name)
b.$ccache=s
return s},
mg(a){var t,s=v.types,r=s[a]
if(typeof r=="string"){t=A.ez(v.typeUniverse,r,!1)
s[a]=t
return t}return r},
me(a){return A.bo(A.n(a))},
hE(a){var t
if(a instanceof A.ac)return A.m6(a.$r,a.ap())
t=a instanceof A.aU?A.j1(a):null
if(t!=null)return t
if(u.dm.b(a))return J.jO(a).a
if(Array.isArray(a))return A.B(a)
return A.db(a)},
bo(a){var t=a.r
return t==null?a.r=new A.ey(a):t},
m6(a,b){var t,s,r=b,q=r.length
if(q===0)return u.bQ
if(0>=q)return A.i(r,0)
t=A.ck(v.typeUniverse,A.hE(r[0]),"@<0>")
for(s=1;s<q;++s){if(!(s<r.length))return A.i(r,s)
t=A.iG(v.typeUniverse,t,A.hE(r[s]))}return A.ck(v.typeUniverse,t,a)},
mR(a){return A.bo(A.ez(v.typeUniverse,a,!1))},
lb(a){var t=this
t.b=A.lH(t)
return t.b(a)},
lH(a){var t,s,r,q,p
if(a===u.K)return A.lk
if(A.bp(a))return A.lo
t=a.w
if(t===6)return A.l9
if(t===1)return A.iS
if(t===7)return A.lf
s=A.lG(a)
if(s!=null)return s
if(t===8){r=a.x
if(a.y.every(A.bp)){a.f="$i"+r
if(r==="k")return A.li
if(a===u.q)return A.lh
return A.ln}}else if(t===10){q=A.m4(a.x,a.y)
p=q==null?A.iS:q
return p==null?A.eB(p):p}return A.l7},
lG(a){if(a.w===8){if(a===u.S)return A.iQ
if(a===u.i||a===u.H)return A.lj
if(a===u.N)return A.lm
if(a===u.y)return A.eZ}return null},
la(a){var t=this,s=A.l6
if(A.bp(t))s=A.kU
else if(t===u.K)s=A.eB
else if(A.bH(t)){s=A.l8
if(t===u.h6)s=A.kR
else if(t===u.dk)s=A.C
else if(t===u.fQ)s=A.aR
else if(t===u.cg)s=A.bm
else if(t===u.cD)s=A.kQ
else if(t===u.an)s=A.kT}else if(t===u.S)s=A.aw
else if(t===u.N)s=A.q
else if(t===u.y)s=A.kO
else if(t===u.H)s=A.hx
else if(t===u.i)s=A.kP
else if(t===u.q)s=A.kS
t.a=s
return t.a(a)},
l7(a){var t=this
if(a==null)return A.bH(t)
return A.mi(v.typeUniverse,A.mh(a,t),t)},
l9(a){if(a==null)return!0
return this.x.b(a)},
ln(a){var t,s=this
if(a==null)return A.bH(s)
t=s.f
if(a instanceof A.t)return!!a[t]
return!!J.X(a)[t]},
li(a){var t,s=this
if(a==null)return A.bH(s)
if(typeof a!="object")return!1
if(Array.isArray(a))return!0
t=s.f
if(a instanceof A.t)return!!a[t]
return!!J.X(a)[t]},
lh(a){var t=this
if(a==null)return!1
if(typeof a=="object"){if(a instanceof A.t)return!!a[t.f]
return!0}if(typeof a=="function")return!0
return!1},
iR(a){if(typeof a=="object"){if(a instanceof A.t)return u.q.b(a)
return!0}if(typeof a=="function")return!0
return!1},
l6(a){var t=this
if(a==null){if(A.bH(t))return a}else if(t.b(a))return a
throw A.V(A.iM(a,t),new Error())},
l8(a){var t=this
if(a==null||t.b(a))return a
throw A.V(A.iM(a,t),new Error())},
iM(a,b){return new A.cg("TypeError: "+A.iw(a,A.ad(b,null)))},
iw(a,b){return A.cA(a)+": type '"+A.ad(A.hE(a),null)+"' is not a subtype of type '"+b+"'"},
ag(a,b){return new A.cg("TypeError: "+A.iw(a,b))},
lf(a){var t=this
return t.x.b(a)||A.hs(v.typeUniverse,t).b(a)},
lk(a){return a!=null},
eB(a){if(a!=null)return a
throw A.V(A.ag(a,"Object"),new Error())},
lo(a){return!0},
kU(a){return a},
iS(a){return!1},
eZ(a){return!0===a||!1===a},
kO(a){if(!0===a)return!0
if(!1===a)return!1
throw A.V(A.ag(a,"bool"),new Error())},
aR(a){if(!0===a)return!0
if(!1===a)return!1
if(a==null)return a
throw A.V(A.ag(a,"bool?"),new Error())},
kP(a){if(typeof a=="number")return a
throw A.V(A.ag(a,"double"),new Error())},
kQ(a){if(typeof a=="number")return a
if(a==null)return a
throw A.V(A.ag(a,"double?"),new Error())},
iQ(a){return typeof a=="number"&&Math.floor(a)===a},
aw(a){if(typeof a=="number"&&Math.floor(a)===a)return a
throw A.V(A.ag(a,"int"),new Error())},
kR(a){if(typeof a=="number"&&Math.floor(a)===a)return a
if(a==null)return a
throw A.V(A.ag(a,"int?"),new Error())},
lj(a){return typeof a=="number"},
hx(a){if(typeof a=="number")return a
throw A.V(A.ag(a,"num"),new Error())},
bm(a){if(typeof a=="number")return a
if(a==null)return a
throw A.V(A.ag(a,"num?"),new Error())},
lm(a){return typeof a=="string"},
q(a){if(typeof a=="string")return a
throw A.V(A.ag(a,"String"),new Error())},
C(a){if(typeof a=="string")return a
if(a==null)return a
throw A.V(A.ag(a,"String?"),new Error())},
kS(a){if(A.iR(a))return a
throw A.V(A.ag(a,"JSObject"),new Error())},
kT(a){if(a==null)return a
if(A.iR(a))return a
throw A.V(A.ag(a,"JSObject?"),new Error())},
iT(a,b){var t,s,r
for(t="",s="",r=0;r<a.length;++r,s=", ")t+=s+A.ad(a[r],b)
return t},
lF(a,b){var t,s,r,q,p,o,n=a.x,m=a.y
if(""===n)return"("+A.iT(m,b)+")"
t=m.length
s=n.split(",")
r=s.length-t
for(q="(",p="",o=0;o<t;++o,p=", "){q+=p
if(r===0)q+="{"
q+=A.ad(m[o],b)
if(r>=0)q+=" "+s[r];++r}return q+"})"},
iO(a2,a3,a4){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0=", ",a1=null
if(a4!=null){t=a4.length
if(a3==null)a3=A.a([],u.s)
else a1=a3.length
s=a3.length
for(r=t;r>0;--r)B.b.p(a3,"T"+(s+r))
for(q=u.X,p="<",o="",r=0;r<t;++r,o=a0){n=a3.length
m=n-1-r
if(!(m>=0))return A.i(a3,m)
p=p+o+a3[m]
l=a4[r]
k=l.w
if(!(k===2||k===3||k===4||k===5||l===q))p+=" extends "+A.ad(l,a3)}p+=">"}else p=""
q=a2.x
j=a2.y
i=j.a
h=i.length
g=j.b
f=g.length
e=j.c
d=e.length
c=A.ad(q,a3)
for(b="",a="",r=0;r<h;++r,a=a0)b+=a+A.ad(i[r],a3)
if(f>0){b+=a+"["
for(a="",r=0;r<f;++r,a=a0)b+=a+A.ad(g[r],a3)
b+="]"}if(d>0){b+=a+"{"
for(a="",r=0;r<d;r+=3,a=a0){b+=a
if(e[r+1])b+="required "
b+=A.ad(e[r+2],a3)+" "+e[r]}b+="}"}if(a1!=null){a3.toString
a3.length=a1}return p+"("+b+") => "+c},
ad(a,b){var t,s,r,q,p,o,n,m=a.w
if(m===5)return"erased"
if(m===2)return"dynamic"
if(m===3)return"void"
if(m===1)return"Never"
if(m===4)return"any"
if(m===6){t=a.x
s=A.ad(t,b)
r=t.w
return(r===11||r===12?"("+s+")":s)+"?"}if(m===7)return"FutureOr<"+A.ad(a.x,b)+">"
if(m===8){q=A.lN(a.x)
p=a.y
return p.length>0?q+("<"+A.iT(p,b)+">"):q}if(m===10)return A.lF(a,b)
if(m===11)return A.iO(a,b,null)
if(m===12)return A.iO(a.x,b,a.y)
if(m===13){o=a.x
n=b.length
o=n-1-o
if(!(o>=0&&o<n))return A.i(b,o)
return b[o]}return"?"},
lN(a){var t=A.jg(a)
if(t!=null)return t
return"minified:"+a},
kN(a,b){var t=a.tR[b]
while(typeof t=="string")t=a.tR[t]
return t},
kM(a,b){var t,s,r,q,p,o=a.eT,n=o[b]
if(n==null)return A.ez(a,b,!1)
else if(typeof n=="number"){t=n
s=A.cj(a,5,"#")
r=A.eA(t)
for(q=0;q<t;++q)r[q]=s
p=A.ci(a,b,r)
o[b]=p
return p}else return n},
kL(a,b){return A.iH(a.tR,b)},
kK(a,b){return A.iH(a.eT,b)},
ez(a,b,c){var t,s=a.eC,r=s.get(b)
if(r!=null)return r
t=A.iF(a,null,b,!1)
s.set(b,t)
return t},
ck(a,b,c){var t,s,r=b.z
if(r==null)r=b.z=new Map()
t=r.get(c)
if(t!=null)return t
s=A.iF(a,b,c,!0)
r.set(c,s)
return s},
iG(a,b,c){var t,s,r,q=b.Q
if(q==null)q=b.Q=new Map()
t=c.as
s=q.get(t)
if(s!=null)return s
r=A.hv(a,b,c.w===9?c.y:[c])
q.set(t,r)
return r},
iF(a,b,c,d){return A.kC(A.kw(a,b,c,d))},
aY(a,b){b.a=A.la
b.b=A.lb
return b},
cj(a,b,c){var t,s,r=a.eC.get(c)
if(r!=null)return r
t=new A.al(null,null)
t.w=b
t.as=c
s=A.aY(a,t)
a.eC.set(c,s)
return s},
iD(a,b,c){var t,s=b.as+"?",r=a.eC.get(s)
if(r!=null)return r
t=A.kI(a,b,s,c)
a.eC.set(s,t)
return t},
kI(a,b,c,d){var t,s,r
if(d){t=b.w
s=!0
if(!A.bp(b))if(!(b===u.c||b===u.T))if(t!==6)s=t===7&&A.bH(b.x)
if(s)return b
else if(t===1)return u.c}r=new A.al(null,null)
r.w=6
r.x=b
r.as=c
return A.aY(a,r)},
iC(a,b,c){var t,s=b.as+"/",r=a.eC.get(s)
if(r!=null)return r
t=A.kG(a,b,s,c)
a.eC.set(s,t)
return t},
kG(a,b,c,d){var t,s
if(d){t=b.w
if(A.bp(b)||b===u.K)return b
else if(t===1)return A.ci(a,"i3",[b])
else if(b===u.c||b===u.T)return u.eH}s=new A.al(null,null)
s.w=7
s.x=b
s.as=c
return A.aY(a,s)},
kJ(a,b){var t,s,r=""+b+"^",q=a.eC.get(r)
if(q!=null)return q
t=new A.al(null,null)
t.w=13
t.x=b
t.as=r
s=A.aY(a,t)
a.eC.set(r,s)
return s},
ch(a){var t,s,r,q=a.length
for(t="",s="",r=0;r<q;++r,s=",")t+=s+a[r].as
return t},
kF(a){var t,s,r,q,p,o=a.length
for(t="",s="",r=0;r<o;r+=3,s=","){q=a[r]
p=a[r+1]?"!":":"
t+=s+q+p+a[r+2].as}return t},
ci(a,b,c){var t,s,r,q=b
if(c.length>0)q+="<"+A.ch(c)+">"
t=a.eC.get(q)
if(t!=null)return t
s=new A.al(null,null)
s.w=8
s.x=b
s.y=c
if(c.length>0)s.c=c[0]
s.as=q
r=A.aY(a,s)
a.eC.set(q,r)
return r},
hv(a,b,c){var t,s,r,q,p,o
if(b.w===9){t=b.x
s=b.y.concat(c)}else{s=c
t=b}r=t.as+(";<"+A.ch(s)+">")
q=a.eC.get(r)
if(q!=null)return q
p=new A.al(null,null)
p.w=9
p.x=t
p.y=s
p.as=r
o=A.aY(a,p)
a.eC.set(r,o)
return o},
iE(a,b,c){var t,s,r="+"+(b+"("+A.ch(c)+")"),q=a.eC.get(r)
if(q!=null)return q
t=new A.al(null,null)
t.w=10
t.x=b
t.y=c
t.as=r
s=A.aY(a,t)
a.eC.set(r,s)
return s},
iB(a,b,c){var t,s,r,q,p,o=b.as,n=c.a,m=n.length,l=c.b,k=l.length,j=c.c,i=j.length,h="("+A.ch(n)
if(k>0){t=m>0?",":""
h+=t+"["+A.ch(l)+"]"}if(i>0){t=m>0?",":""
h+=t+"{"+A.kF(j)+"}"}s=o+(h+")")
r=a.eC.get(s)
if(r!=null)return r
q=new A.al(null,null)
q.w=11
q.x=b
q.y=c
q.as=s
p=A.aY(a,q)
a.eC.set(s,p)
return p},
hw(a,b,c,d){var t,s=b.as+("<"+A.ch(c)+">"),r=a.eC.get(s)
if(r!=null)return r
t=A.kH(a,b,c,s,d)
a.eC.set(s,t)
return t},
kH(a,b,c,d,e){var t,s,r,q,p,o,n,m
if(e){t=c.length
s=A.eA(t)
for(r=0,q=0;q<t;++q){p=c[q]
if(p.w===1){s[q]=p;++r}}if(r>0){o=A.bn(a,b,s,0)
n=A.bG(a,c,s,0)
return A.hw(a,o,n,c!==n)}}m=new A.al(null,null)
m.w=12
m.x=b
m.y=c
m.as=d
return A.aY(a,m)},
kw(a,b,c,d){return{u:a,e:b,r:c,s:[],p:0,n:d}},
kC(a){var t,s,r,q,p,o,n,m=a.r,l=a.s
for(t=m.length,s=0;s<t;){r=m.charCodeAt(s)
if(r>=48&&r<=57)s=A.ky(s+1,r,m,l)
else if((((r|32)>>>0)-97&65535)<26||r===95||r===36||r===124)s=A.iy(a,s,m,l,!1)
else if(r===46)s=A.iy(a,s,m,l,!0)
else{++s
switch(r){case 44:break
case 58:l.push(!1)
break
case 33:l.push(!0)
break
case 59:l.push(A.bj(a.u,a.e,l.pop()))
break
case 94:l.push(A.kJ(a.u,l.pop()))
break
case 35:l.push(A.cj(a.u,5,"#"))
break
case 64:l.push(A.cj(a.u,2,"@"))
break
case 126:l.push(A.cj(a.u,3,"~"))
break
case 60:l.push(a.p)
a.p=l.length
break
case 62:A.kA(a,l)
break
case 38:A.kz(a,l)
break
case 63:q=a.u
l.push(A.iD(q,A.bj(q,a.e,l.pop()),a.n))
break
case 47:q=a.u
l.push(A.iC(q,A.bj(q,a.e,l.pop()),a.n))
break
case 40:l.push(-3)
l.push(a.p)
a.p=l.length
break
case 41:A.kx(a,l)
break
case 91:l.push(a.p)
a.p=l.length
break
case 93:p=l.splice(a.p)
A.iz(a.u,a.e,p)
a.p=l.pop()
l.push(p)
l.push(-1)
break
case 123:l.push(a.p)
a.p=l.length
break
case 125:p=l.splice(a.p)
A.kD(a.u,a.e,p)
a.p=l.pop()
l.push(p)
l.push(-2)
break
case 43:o=m.indexOf("(",s)
l.push(m.substring(s,o))
l.push(-4)
l.push(a.p)
a.p=l.length
s=o+1
break
default:throw"Bad character "+r}}}n=l.pop()
return A.bj(a.u,a.e,n)},
ky(a,b,c,d){var t,s,r=b-48
for(t=c.length;a<t;++a){s=c.charCodeAt(a)
if(!(s>=48&&s<=57))break
r=r*10+(s-48)}d.push(r)
return a},
iy(a,b,c,d,e){var t,s,r,q,p,o,n=b+1
for(t=c.length;n<t;++n){s=c.charCodeAt(n)
if(s===46){if(e)break
e=!0}else{if(!((((s|32)>>>0)-97&65535)<26||s===95||s===36||s===124))r=s>=48&&s<=57
else r=!0
if(!r)break}}q=c.substring(b,n)
if(e){t=a.u
p=a.e
if(p.w===9)p=p.x
o=A.kN(t,p.x)[q]
if(o==null)A.ay('No "'+q+'" in "'+A.kn(p)+'"')
d.push(A.ck(t,p,o))}else d.push(q)
return n},
kA(a,b){var t,s=a.u,r=A.ix(a,b),q=b.pop()
if(typeof q=="string")b.push(A.ci(s,q,r))
else{t=A.bj(s,a.e,q)
switch(t.w){case 11:b.push(A.hw(s,t,r,a.n))
break
default:b.push(A.hv(s,t,r))
break}}},
kx(a,b){var t,s,r,q=a.u,p=b.pop(),o=null,n=null
if(typeof p=="number")switch(p){case-1:o=b.pop()
break
case-2:n=b.pop()
break
default:b.push(p)
break}else b.push(p)
t=A.ix(a,b)
p=b.pop()
switch(p){case-3:p=b.pop()
if(o==null)o=q.sEA
if(n==null)n=q.sEA
s=A.bj(q,a.e,p)
r=new A.d2()
r.a=t
r.b=o
r.c=n
b.push(A.iB(q,s,r))
return
case-4:b.push(A.iE(q,b.pop(),t))
return
default:throw A.j(A.cu("Unexpected state under `()`: "+A.c(p)))}},
kz(a,b){var t=b.pop()
if(0===t){b.push(A.cj(a.u,1,"0&"))
return}if(1===t){b.push(A.cj(a.u,4,"1&"))
return}throw A.j(A.cu("Unexpected extended operation "+A.c(t)))},
ix(a,b){var t=b.splice(a.p)
A.iz(a.u,a.e,t)
a.p=b.pop()
return t},
bj(a,b,c){if(typeof c=="string")return A.ci(a,c,a.sEA)
else if(typeof c=="number"){b.toString
return A.kB(a,b,c)}else return c},
iz(a,b,c){var t,s=c.length
for(t=0;t<s;++t)c[t]=A.bj(a,b,c[t])},
kD(a,b,c){var t,s=c.length
for(t=2;t<s;t+=3)c[t]=A.bj(a,b,c[t])},
kB(a,b,c){var t,s,r=b.w
if(r===9){if(c===0)return b.x
t=b.y
s=t.length
if(c<=s)return t[c-1]
c-=s
b=b.x
r=b.w}else if(c===0)return b
if(r!==8)throw A.j(A.cu("Indexed base must be an interface type"))
t=b.y
if(c<=t.length)return t[c-1]
throw A.j(A.cu("Bad index "+c+" for "+b.u(0)))},
mi(a,b,c){var t,s=b.d
if(s==null)s=b.d=new Map()
t=s.get(c)
if(t==null){t=A.O(a,b,null,c,null)
s.set(c,t)}return t},
O(a,b,c,d,e){var t,s,r,q,p,o,n,m,l,k,j
if(b===d)return!0
if(A.bp(d))return!0
t=b.w
if(t===4)return!0
if(A.bp(b))return!1
if(b.w===1)return!0
s=t===13
if(s)if(A.O(a,c[b.x],c,d,e))return!0
r=d.w
q=u.c
if(b===q||b===u.T){if(r===7)return A.O(a,b,c,d.x,e)
return d===q||d===u.T||r===6}if(d===u.K){if(t===7)return A.O(a,b.x,c,d,e)
return t!==6}if(t===7){if(!A.O(a,b.x,c,d,e))return!1
return A.O(a,A.hs(a,b),c,d,e)}if(t===6)return A.O(a,q,c,d,e)&&A.O(a,b.x,c,d,e)
if(r===7){if(A.O(a,b,c,d.x,e))return!0
return A.O(a,b,c,A.hs(a,d),e)}if(r===6)return A.O(a,b,c,q,e)||A.O(a,b,c,d.x,e)
if(s)return!1
q=t!==11
if((!q||t===12)&&d===u.Z)return!0
p=t===10
if(p&&d===u.gT)return!0
if(r===12){if(b===u.cj)return!0
if(t!==12)return!1
o=b.y
n=d.y
m=o.length
if(m!==n.length)return!1
c=c==null?o:o.concat(c)
e=e==null?n:n.concat(e)
for(l=0;l<m;++l){k=o[l]
j=n[l]
if(!A.O(a,k,c,j,e)||!A.O(a,j,e,k,c))return!1}return A.iP(a,b.x,c,d.x,e)}if(r===11){if(b===u.cj)return!0
if(q)return!1
return A.iP(a,b,c,d,e)}if(t===8){if(r!==8)return!1
return A.lg(a,b,c,d,e)}if(p&&r===10)return A.ll(a,b,c,d,e)
return!1},
iP(a2,a3,a4,a5,a6){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1
if(!A.O(a2,a3.x,a4,a5.x,a6))return!1
t=a3.y
s=a5.y
r=t.a
q=s.a
p=r.length
o=q.length
if(p>o)return!1
n=o-p
m=t.b
l=s.b
k=m.length
j=l.length
if(p+k<o+j)return!1
for(i=0;i<p;++i){h=r[i]
if(!A.O(a2,q[i],a6,h,a4))return!1}for(i=0;i<n;++i){h=m[i]
if(!A.O(a2,q[p+i],a6,h,a4))return!1}for(i=0;i<j;++i){h=m[n+i]
if(!A.O(a2,l[i],a6,h,a4))return!1}g=t.c
f=s.c
e=g.length
d=f.length
for(c=0,b=0;b<d;b+=3){a=f[b]
for(;;){if(c>=e)return!1
a0=g[c]
c+=3
if(a<a0)return!1
a1=g[c-2]
if(a0<a){if(a1)return!1
continue}h=f[b+1]
if(a1&&!h)return!1
h=g[c-1]
if(!A.O(a2,f[b+2],a6,h,a4))return!1
break}}while(c<e){if(g[c+1])return!1
c+=3}return!0},
lg(a,b,c,d,e){var t,s,r,q,p,o=b.x,n=d.x
while(o!==n){t=a.tR[o]
if(t==null)return!1
if(typeof t=="string"){o=t
continue}s=t[n]
if(s==null)return!1
r=s.length
q=r>0?new Array(r):v.typeUniverse.sEA
for(p=0;p<r;++p)q[p]=A.ck(a,b,s[p])
return A.iI(a,q,null,c,d.y,e)}return A.iI(a,b.y,null,c,d.y,e)},
iI(a,b,c,d,e,f){var t,s=b.length
for(t=0;t<s;++t)if(!A.O(a,b[t],d,e[t],f))return!1
return!0},
ll(a,b,c,d,e){var t,s=b.y,r=d.y,q=s.length
if(q!==r.length)return!1
if(b.x!==d.x)return!1
for(t=0;t<q;++t)if(!A.O(a,s[t],c,r[t],e))return!1
return!0},
bH(a){var t=a.w,s=!0
if(!(a===u.c||a===u.T))if(!A.bp(a))if(t!==6)s=t===7&&A.bH(a.x)
return s},
bp(a){var t=a.w
return t===2||t===3||t===4||t===5||a===u.X},
iH(a,b){var t,s,r=Object.keys(b),q=r.length
for(t=0;t<q;++t){s=r[t]
a[s]=b[s]}},
eA(a){return a>0?new Array(a):v.typeUniverse.sEA},
al:function al(a,b){var _=this
_.a=a
_.b=b
_.r=_.f=_.d=_.c=null
_.w=0
_.as=_.Q=_.z=_.y=_.x=null},
d2:function d2(){this.c=this.b=this.a=null},
ey:function ey(a){this.a=a},
d1:function d1(){},
cg:function cg(a){this.a=a},
iA(a,b,c){return 0},
aQ:function aQ(a,b){var _=this
_.a=a
_.e=_.d=_.c=_.b=null
_.$ti=b},
bF:function bF(a,b){this.a=a
this.$ti=b},
cK(a,b){return new A.aJ(a.i("@<0>").E(b).i("aJ<1,2>"))},
G(a,b,c){return b.i("@<0>").E(c).i("ic<1,2>").a(A.m8(a,new A.aJ(b.i("@<0>").E(c).i("aJ<1,2>"))))},
E(a,b){return new A.aJ(a.i("@<0>").E(b).i("aJ<1,2>"))},
ke(a){return new A.aP(a.i("aP<0>"))},
cL(a){return new A.aP(a.i("aP<0>"))},
e(a,b){return b.i("id<0>").a(A.m9(a,new A.aP(b.i("aP<0>"))))},
hu(){var t=Object.create(null)
t["<non-identifier-key>"]=t
delete t["<non-identifier-key>"]
return t},
ew(a,b,c){var t=new A.bi(a,b,c.i("bi<0>"))
t.c=a.e
return t},
i6(a,b){var t,s,r=new A.bf(a.a,a.b,a.c)
if(!r.k())return null
t=u.F
do{s=r.d
if(s==null)s=t.a(s)}while(r.k())
return s},
hn(a,b,c){var t=A.cK(b,c)
a.X(0,new A.dL(t,b,c))
return t},
by(a,b,c){var t=A.cK(b,c)
t.G(0,a)
return t},
cM(a,b){var t=A.ke(b)
t.G(0,a)
return t},
kf(a,b){var t=u.U
return J.cs(t.a(a),t.a(b))},
hp(a){var t,s
if(A.hK(a))return"{...}"
t=new A.bd("")
try{s={}
B.b.p($.ae,a)
t.a+="{"
s.a=!0
a.X(0,new A.dN(s,t))
t.a+="}"}finally{if(0>=$.ae.length)return A.i($.ae,-1)
$.ae.pop()}s=t.a
return s.charCodeAt(0)==0?s:s},
aP:function aP(a){var _=this
_.a=0
_.f=_.e=_.d=_.c=_.b=null
_.r=0
_.$ti=a},
d5:function d5(a){this.a=a
this.b=null},
bi:function bi(a,b,c){var _=this
_.a=a
_.b=b
_.d=_.c=null
_.$ti=c},
dL:function dL(a,b,c){this.a=a
this.b=b
this.c=c},
D:function D(){},
v:function v(){},
dM:function dM(a){this.a=a},
dN:function dN(a,b){this.a=a
this.b=b},
c9:function c9(a,b){this.a=a
this.$ti=b},
ca:function ca(a,b,c){var _=this
_.a=a
_.b=b
_.c=null
_.$ti=c},
aW:function aW(){},
cf:function cf(){},
lC(a,b){var t,s,r,q=null
try{q=JSON.parse(a)}catch(s){t=A.dd(s)
r=A.cB(String(t),null)
throw A.j(r)}r=A.eM(q)
return r},
eM(a){var t
if(a==null)return null
if(typeof a!="object")return a
if(!Array.isArray(a))return new A.d3(a,Object.create(null))
for(t=0;t<a.length;++t)a[t]=A.eM(a[t])
return a},
ia(a,b,c){return new A.bU(a,b)},
l_(a){return a.cp()},
ku(a,b){return new A.et(a,[],A.m1())},
kv(a,b,c){var t,s=new A.bd(""),r=A.ku(s,b)
r.aD(a)
t=s.a
return t.charCodeAt(0)==0?t:t},
d3:function d3(a,b){this.a=a
this.b=b
this.c=null},
es:function es(a){this.a=a},
d4:function d4(a){this.a=a},
cx:function cx(){},
cz:function cz(){},
bU:function bU(a,b){this.a=a
this.b=b},
cI:function cI(a,b){this.a=a
this.b=b},
dH:function dH(){},
dJ:function dJ(a){this.b=a},
dI:function dI(a){this.a=a},
eu:function eu(){},
ev:function ev(a,b){this.a=a
this.b=b},
et:function et(a,b,c){this.c=a
this.a=b
this.b=c},
cq(a){var t=A.av(a,null)
if(t!=null)return t
throw A.j(A.cB(a,null))},
ho(a,b,c,d){var t,s=c?J.i7(a,d):J.ka(a,d)
if(a!==0&&b!=null)for(t=0;t<s.length;++t)s[t]=b
return s},
kg(a,b,c){var t,s,r=A.a([],c.i("p<0>"))
for(t=a.length,s=0;s<a.length;a.length===t||(0,A.o)(a),++s)B.b.p(r,c.a(a[s]))
r.$flags=1
return r},
ie(a,b,c){var t=A.a3(a,c)
return t},
a3(a,b){var t,s
if(Array.isArray(a))return A.a(a.slice(0),b.i("p<0>"))
t=A.a([],b.i("p<0>"))
for(s=J.z(a);s.k();)B.b.p(t,s.gn())
return t},
f(a,b,c){return new A.aI(a,A.hk(a,!1,b,c,!1,""))},
iu(a,b,c){var t=J.z(b)
if(!t.k())return a
if(c.length===0){do a+=A.c(t.gn())
while(t.k())}else{a+=A.c(t.gn())
while(t.k())a=a+c+A.c(t.gn())}return a},
k2(a,b,c,d,e,f,g,h,i){var t="microsecond",s=A.kl(a,b,c,d,e,f,g,h,i)
if(s==null)return null
if(h>999)A.ay(A.T(h,0,999,t,null))
if(s<-864e13||s>864e13)A.ay(A.T(s,-864e13,864e13,"millisecondsSinceEpoch",null))
if(s===864e13&&h!==0)A.ay(A.jS(h,t,"Time including microseconds is outside valid range"))
return new A.aD(s,h,i)},
k4(a){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d=$.jj().ag(a)
if(d!=null){t=new A.dq()
s=d.b
if(1>=s.length)return A.i(s,1)
r=s[1]
r.toString
q=A.cq(r)
if(2>=s.length)return A.i(s,2)
r=s[2]
r.toString
p=A.cq(r)
if(3>=s.length)return A.i(s,3)
r=s[3]
r.toString
o=A.cq(r)
if(4>=s.length)return A.i(s,4)
n=t.$1(s[4])
if(5>=s.length)return A.i(s,5)
m=t.$1(s[5])
if(6>=s.length)return A.i(s,6)
l=t.$1(s[6])
if(7>=s.length)return A.i(s,7)
k=new A.dr().$1(s[7])
j=B.d.aq(k,1000)
r=s.length
if(8>=r)return A.i(s,8)
i=s[8]!=null
if(i){if(9>=r)return A.i(s,9)
h=s[9]
if(h!=null){g=h==="-"?-1:1
if(10>=r)return A.i(s,10)
r=s[10]
r.toString
f=A.cq(r)
if(11>=s.length)return A.i(s,11)
m-=g*(t.$1(s[11])+60*f)}}e=A.k2(q,p,o,n,m,l,j,k%1000,i)
if(e==null)throw A.j(A.cB("Time out of range",a))
return e}else throw A.j(A.cB("Invalid date format",a))},
i2(a){var t,s
try{t=A.k4(a)
return t}catch(s){if(A.dd(s) instanceof A.bQ)return null
else throw s}},
i1(a){var t=Math.abs(a),s=a<0?"-":""
if(t>=1000)return""+a
if(t>=100)return s+"0"+t
if(t>=10)return s+"00"+t
return s+"000"+t},
k3(a){var t=Math.abs(a),s=a<0?"-":"+"
if(t>=1e5)return s+t
return s+"0"+t},
dp(a){if(a>=100)return""+a
if(a>=10)return"0"+a
return"00"+a},
aE(a){if(a>=10)return""+a
return"0"+a},
k5(a,b){var t,s,r=A.E(u.N,b)
for(t=0;t<4;++t){s=a[t]
r.j(0,s.b,s)}return r},
cA(a){if(typeof a=="number"||A.eZ(a)||a==null)return J.aT(a)
if(typeof a=="string")return JSON.stringify(a)
return A.iq(a)},
cu(a){return new A.ct(a)},
di(a){return new A.aA(!1,null,null,a)},
jS(a,b,c){return new A.aA(!0,a,b,c)},
e8(a,b){return new A.bZ(null,null,!0,a,b,"Value not in range")},
T(a,b,c,d,e){return new A.bZ(b,c,!0,a,d,"Invalid value")},
ir(a,b,c){if(0>a||a>c)throw A.j(A.T(a,0,c,"start",null))
if(b!=null){if(a>b||b>c)throw A.j(A.T(b,a,c,"end",null))
return b}return c},
hr(a,b){if(a<0)throw A.j(A.T(a,0,null,b,null))
return a},
hi(a,b,c,d){return new A.cC(b,!0,a,d,"Index out of range")},
cZ(a){return new A.c5(a)},
it(a){return new A.bB(a)},
N(a){return new A.cy(a)},
cB(a,b){return new A.bQ(a,b)},
k9(a,b,c){var t,s
if(A.hK(a)){if(b==="("&&c===")")return"(...)"
return b+"..."+c}t=A.a([],u.s)
B.b.p($.ae,a)
try{A.lp(a,t)}finally{if(0>=$.ae.length)return A.i($.ae,-1)
$.ae.pop()}s=A.iu(b,u.hf.a(t),", ")+c
return s.charCodeAt(0)==0?s:s},
hj(a,b,c){var t,s
if(A.hK(a))return b+"..."+c
t=new A.bd(b)
B.b.p($.ae,a)
try{s=t
s.a=A.iu(s.a,a,", ")}finally{if(0>=$.ae.length)return A.i($.ae,-1)
$.ae.pop()}t.a+=c
s=t.a
return s.charCodeAt(0)==0?s:s},
lp(a,b){var t,s,r,q,p,o,n,m=a.gt(a),l=0,k=0
for(;;){if(!(l<80||k<3))break
if(!m.k())return
t=A.c(m.gn())
B.b.p(b,t)
l+=t.length+2;++k}if(!m.k()){if(k<=5)return
if(0>=b.length)return A.i(b,-1)
s=b.pop()
if(0>=b.length)return A.i(b,-1)
r=b.pop()}else{q=m.gn();++k
if(!m.k()){if(k<=4){B.b.p(b,A.c(q))
return}s=A.c(q)
if(0>=b.length)return A.i(b,-1)
r=b.pop()
l+=s.length+2}else{p=m.gn();++k
for(;m.k();q=p,p=o){o=m.gn();++k
if(k>100){for(;;){if(!(l>75&&k>3))break
if(0>=b.length)return A.i(b,-1)
l-=b.pop().length+2;--k}B.b.p(b,"...")
return}}r=A.c(q)
s=A.c(p)
l+=s.length+r.length+4}}if(k>b.length+2){l+=5
n="..."}else n=null
for(;;){if(!(l>80&&b.length>3))break
if(0>=b.length)return A.i(b,-1)
l-=b.pop().length+2
if(n==null){l+=5
n="..."}}if(n!=null)B.b.p(b,n)
B.b.p(b,r)
B.b.p(b,s)},
ig(a,b,c,d,e){return new A.b1(a,b.i("@<0>").E(c).E(d).E(e).i("b1<1,2,3,4>"))},
e3(a,b,c,d){var t
if(B.l===c){t=B.d.gN(a)
b=J.ap(b)
return A.el(A.aL(A.aL($.de(),t),b))}if(B.l===d){t=B.d.gN(a)
b=J.ap(b)
c=J.ap(c)
return A.el(A.aL(A.aL(A.aL($.de(),t),b),c))}t=B.d.gN(a)
b=J.ap(b)
c=J.ap(c)
d=J.ap(d)
d=A.el(A.aL(A.aL(A.aL(A.aL($.de(),t),b),c),d))
return d},
kj(a){var t,s,r=$.de()
for(t=a.length,s=0;s<a.length;a.length===t||(0,A.o)(a),++s)r=A.aL(r,J.ap(a[s]))
return A.el(r)},
kX(a,b){return 65536+((a&1023)<<10)+(b&1023)},
aD:function aD(a,b,c){this.a=a
this.b=b
this.c=c},
dq:function dq(){},
dr:function dr(){},
d0:function d0(){},
J:function J(){},
ct:function ct(a){this.a=a},
c4:function c4(){},
aA:function aA(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
bZ:function bZ(a,b,c,d,e,f){var _=this
_.e=a
_.f=b
_.a=c
_.b=d
_.c=e
_.d=f},
cC:function cC(a,b,c,d,e){var _=this
_.f=a
_.a=b
_.b=c
_.c=d
_.d=e},
c5:function c5(a){this.a=a},
bB:function bB(a){this.a=a},
cy:function cy(a){this.a=a},
c1:function c1(){},
er:function er(a){this.a=a},
bQ:function bQ(a,b){this.a=a
this.b=b},
h:function h(){},
u:function u(a,b,c){this.a=a
this.b=b
this.$ti=c},
bW:function bW(){},
t:function t(){},
cS:function cS(a){var _=this
_.a=a
_.c=_.b=0
_.d=-1},
bd:function bd(a){this.a=a},
fb(a){var t=!1
if(a!=null)if(!(typeof a=="string"&&B.a.l(a).length===0))if(!(u.j.b(a)&&J.ai(a)))t=!(u.f.b(a)&&a.gB(a))
return t},
hG(a,b,c){var t,s,r,q,p,o,n,m,l,k,j="pintura",i="estado_material",h=A.aS(a.at)
if(h.gB(h))return B.c
t=b.aR(a.c)
s=A.a([],u.s)
r=u.R
q=A.a([],r)
for(p=0;p<3;++p){o=t.a1(B.dK[p])
if(o!=null)q.push(o)}r=A.a([],r)
for(o=q.length,p=0;p<q.length;q.length===o||(0,A.o)(q),++p){n=q[p]
if(t.ai(n,h))r.push(n)}if(r.length!==0&&!B.b.A(r,new A.fr(h)))B.b.p(s,"sem estado (da pintura ou do material)")
r=h.h(0,j)
m=B.a.l(A.c(r==null?"":r))
l=m.length!==0&&m!=="sem pintura"
k=B.b.A(A.a([t.a1("estado"),t.a1(i)],u.bG),new A.fs(h))
if(l&&k)B.b.p(s,"estado marcado duas vezes (pintura e material): vale o da pintura")
if(A.fb(h.h(0,"defeitos")))r=J.P(h.h(0,"estado"),"novo")||J.P(h.h(0,i),"novo")
else r=!1
if(r)B.b.p(s,"marcado como novo, mas tem defeito")
if(J.P(h.h(0,"_pintura_fora_da_garantia"),!0))B.b.p(s,"pintura fora da garantia: confirmado que n\xe3o \xe9 nova")
else if(B.r.T(B.a.l(c).toLowerCase())&&B.ah.m(0,t.a)&&A.fb(h.h(0,j))&&!J.P(h.h(0,j),"nova"))B.b.p(s,"garantia "+A.hL(c)+": a pintura deveria ser nova")
for(r=A.cn(h),q=r.length,p=0;p<r.length;r.length===q||(0,A.o)(r),++p){n=r[p]
o=n.a
if(A.fA(o)&&n.r.length===0)B.b.p(s,o+': falta dizer a l\xe2mpada (ou "sem l\xe2mpada")')}return s},
hL(a){var t,s,r,q=B.a.l(a).toLowerCase()
for(t=0;t<9;++t){s=B.bJ[t]
r=s.b
if(s.a===q)return r}s=B.r.h(0,q)
return s==null?a:s},
ja(a,b){var t,s
if(!B.r.T(B.a.l(b).toLowerCase()))return null
t=A.f("(?<![\\p{L}])(velh[oa]s?|usad[oa]s?|danificad[oa]s?|desgastad[oa]s?)(?![\\p{L}])",!1,!0).ag(a)
if(t==null)s=null
else{s=t.b
if(1>=s.length)return A.i(s,1)
s=s[1]}return s},
fr:function fr(a){this.a=a},
fs:function fs(a){this.a=a},
lQ(a,a0){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c=null,b=A.a([],u.s)
for(t=a.length,s=0;s<a.length;a.length===t||(0,A.o)(a),++s){r=a[s]
q=r.a
p=q.a
o=q.b
n=o-r.b
if(n>0){m=n===1?p:A.bJ(n,p,c,c)
l=m.length
if(!(l===0)){if(0>=l)return A.i(m,0)
m=m[0].toUpperCase()+B.a.K(m,1)}B.b.p(b,m+" faltando (na entrada: "+A.bJ(o,p,c,c)+"), fazer substitui\xe7\xe3o.")}k=r.c-q.x
if(k>0){j=k===1?"uma l\xe2mpada queimada":A.ax(k,!0)+" l\xe2mpadas queimadas"
m=p+" com "+j+" a mais que na entrada"
l=m.length
if(!(l===0)){if(0>=l)return A.i(m,0)
m=m[0].toUpperCase()+B.a.K(m,1)}B.b.p(b,m+", trocar a l\xe2mpada.")}m=q.d
l=B.b.m(B.h,m)?"":m
i=r.d
h=B.b.a_(B.q,B.a.l(l).toLowerCase())
g=B.b.a_(B.q,B.a.l(i).toLowerCase())
if(h>=0&&g>h){f=o>1?A.cr(p):p
o=A.cp(i,p,o)
if(B.b.m(B.h,m))m=""
m=f+" "+o+" (na entrada: "+m+")"
e=A.aZ(m,a0)
o=m.length
if(o===0)o=m
else{if(0>=o)return A.i(m,0)
o=m[0].toUpperCase()+B.a.K(m,1)}if(0>=e.length)return A.i(e,0)
B.b.p(b,o+", "+e[0].toLowerCase()+B.a.K(e,1)+".")}o=q.z
if(o.length!==0&&B.a.l(r.e).toLowerCase()!==o.toLowerCase()){m=B.a.l(r.e)
d=m.length===0?"sem a marca":"agora "+m
m=p.length
if(m===0)m=p
else{if(0>=m)return A.i(p,0)
m=p[0].toUpperCase()+B.a.K(p,1)}B.b.p(b,m+" trocado: na entrada "+o+", "+d+", fazer substitui\xe7\xe3o pelo original.")}}return b},
bY:function bY(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
dl(a6){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2=null,a3="quantidade",a4="problema",a5=a6.h(0,"nome")
a5=B.a.l(A.c(a5==null?"":a5))
t=A.bm(a6.h(0,a3))
t=t==null?a2:B.e.S(t)
if(t==null)t=1
s=a6.h(0,"material")
s=B.a.l(A.c(s==null?"":s))
r=a6.h(0,"estado")
r=B.a.l(A.c(r==null?"":r))
q=a6.h(0,"completude")
q=B.a.l(A.c(q==null?"":q))
p=a6.h(0,"funcionamento")
p=B.a.l(A.c(p==null?"":p))
o=a6.h(0,"lampada")
o=B.a.l(A.c(o==null?"":o))
n=A.bm(a6.h(0,"lampadas"))
n=n==null?a2:B.e.S(n)
n=B.d.S(B.d.av(n==null?0:n,0,99))
m=A.bm(a6.h(0,"queimadas"))
m=m==null?a2:B.e.S(m)
m=B.d.S(B.d.av(m==null?0:m,0,999))
l=a6.h(0,"tipo")
l=B.a.l(A.c(l==null?"":l))
k=a6.h(0,"marca")
k=B.a.l(A.c(k==null?"":k))
j=u.N
i=A.E(j,u.S)
h=u.Y.a(a6.h(0,"por_tipo"))
h=(h==null?B.aa:h).gV()
h=h.gt(h)
while(h.k()){g=h.gn()
f=g.a
if(B.a.l(A.c(f)).length!==0){e=A.bm(g.b)
e=e==null?a2:B.e.S(e)
e=(e==null?0:e)>0}else e=!1
if(e)i.j(0,B.a.l(A.c(f)),B.e.S(A.hx(g.b)))}h=a6.h(0,"variante")
h=B.a.l(A.c(h==null?"":h))
g=a6.h(0,"obs")
g=B.a.l(A.c(g==null?"":g))
f=A.a([],u.V)
e=u.g.a(a6.h(0,"excecoes"))
e=J.z(e==null?B.f:e)
d=u.f
c=u.X
while(e.k()){b=e.gn()
if(d.b(b)){a=b.h(0,a4)
a=B.a.l(A.c(a==null?"":a)).length!==0}else a=!1
if(a){a=b.M(0,j,c)
a0=a.a
a=a.$ti.i("4?")
a1=A.bm(a.a(a0.h(0,a3)))
a1=a1==null?a2:B.e.S(a1)
a1=B.d.S(B.d.av(a1==null?1:a1,1,9999))
a0=a.a(a0.h(0,a4))
f.push(new A.ar(a1,B.a.l(A.c(a0==null?"":a0))))}}return new A.Z(a5,t,s,r,q,p,o,n,m,l,k,i,h,g,f).gab()},
fA(a){var t=a.toLowerCase()
if(B.a.C(t,"l\xe2mpada")||B.a.C(t,"lampada")||B.a.C(t,"bocal"))return!1
return B.b.A(B.bL,B.a.gal(t))},
je(a,b){var t,s,r="fluorescente compacta",q="fluorescente tubular",p=b>1
if(a==="sem l\xe2mpada")return p?"sem l\xe2mpadas":"sem l\xe2mpada"
t=p?"l\xe2mpadas":"l\xe2mpada"
switch(a){case"LED":s="de LED"
break
case"incandescente":s=p?"incandescentes":"incandescente"
break
case"fluorescente compacta":s=p?"fluorescentes compactas":r
break
case"fluorescente tubular":s=p?"fluorescentes tubulares":q
break
case"dicroica":s=p?"dicroicas":"dicroica"
break
default:s=a
break}return"com "+t+" "+s},
mI(a,b,c){var t
if(c<=0||a==="sem l\xe2mpada")return A.je(a,b)
t=B.a.aB(A.je(a,c),"com ","com "+A.ax(c,!0)+" ")
return t+(b>1?" cada":"")},
l5(a,b,c){var t,s,r,q,p,o,n="queimada",m=a.r==="sem l\xe2mpada",l=m?"":a.ga9(),k=a.x
if(k<=0||m){m=A.a([],u.s)
if(l.length!==0)m.push(c.$1(l))
return m}m=a.w
t=m>0?m*b:0
m=t>0
if(m)k=B.d.S(B.d.av(k,0,t))
s=t-k
r=A.ax(k,!0)
q=k>1
p=q?"queimadas":n
o=r+" "+p
if(m&&s<=0)return A.a([q?"todas queimadas":n],u.s)
if(m)return A.a([A.ax(s,!0)+" funcionando e "+o],u.s)
m=A.a([],u.s)
if(l.length!==0)m.push(c.$1(l))
m.push("com "+o)
return m},
jf(a,b,c){var t,s,r=B.a.l(a)
if(B.a.m(r," ")||r.length===0)return r
t=A.a5(b)&&B.a.H(r,"o")?B.a.D(r,0,r.length-1)+"a":r
if(c>1){s=A.f("[aeiou\xe1\xe9\xed\xf3\xfa]$",!0,!1)
if(s.b.test(t))t+="s"
else if(B.a.H(t,"r"))t+="es"}return t},
fT(a){var t=new A.fU(B.a.l(a.toLowerCase())),s=u.s
if(t.$1(A.a(["batente","guarni\xe7\xe3o","guarnicao","alizar","marco"],s)))return"no mesmo padr\xe3o da porta"
if(t.$1(A.a(["rodap\xe9","rodape","soleira","filete"],s)))return"no mesmo padr\xe3o do piso"
if(t.$1(A.a(["peitoril"],s)))return"no mesmo padr\xe3o da soleira"
if(t.$1(A.a(["moldura de gesso","moldura do teto","sanca","roda-teto","rodateto","cimalha","tabica"],s)))return"no mesmo padr\xe3o do teto"
if(t.$1(A.a(["rodabanca","front\xe3o","frontao"],s)))return"no mesmo padr\xe3o da bancada"
return null},
lt(a){var t=A.fT(a)
if(t==="no mesmo padr\xe3o do piso"||t==="no mesmo padr\xe3o da soleira"){if(B.a.C(a.toLowerCase(),"rodap"))return A.a(["madeira","MDF","poliestireno","PVC","porcelanato","cer\xe2mica","granito","m\xe1rmore"],u.s)
return A.a(["granito","m\xe1rmore","quartzo","porcelanato","madeira","alum\xednio"],u.s)}if(t==="no mesmo padr\xe3o do teto")return A.a(["gesso","drywall","poliestireno","madeira","PU"],u.s)
if(t==="no mesmo padr\xe3o da bancada")return A.a(["granito","m\xe1rmore","quartzo","porcelanato","inox"],u.s)
return B.aH},
lD(a,b,c){var t,s,r,q=new A.f9(a)
A:{if("box"===b){t=u.s
if(q.$1(A.a(["puxador"],t)))return B.fx
if(q.$1(A.a(["folha"],t)))return B.fw
if(q.$1(A.a(["roldana"],t)))return B.h5
if(q.$1(A.a(["trilho","perfil"],t)))return B.fX
if(q.$1(A.a(["veda\xe7\xe3o","vedacao"],t)))return B.fD
if(q.$1(A.a(["trinco"],t)))return B.fH
break A}if("pia_gabinete"===b||"planejado"===b||"bancada"===b||"tanque"===b){t=u.s
if(q.$1(A.a(["porta"],t))){s=A.f("arm\xe1rio|armario|roupeiro|guarda-roupa|espelheira|closet",!0,!1)
r=s.b.test(c.toLowerCase())
s=A.a(["de giro","de correr"],t)
if(b==="planejado")B.b.G(s,A.a(["basculante","de abrir para cima"],t))
if(r)B.b.G(s,A.a(["com espelho","de vidro"],t))
return new A.m("Abertura",s,B.bx,B.a1,!0,!0,"",B.c)}if(q.$1(A.a(["lixeira"],t)))return B.fi
break A}if("eletrodomestico"===b){t=u.s
if(q.$1(A.a(["prateleira"],t)))return B.fc
if(q.$1(A.a(["gaveta"],t)))return B.fG
break A}if("janela"===b){if(q.$1(A.a(["puxador"],u.s)))return B.fj
break A}if("portao"===b){if(q.$1(A.a(["motor","central","sensor","cremalheira"],u.s)))return B.fR
break A}if("piscina"===b||"banheira"===b){if(q.$1(A.a(["motor","bomba","motobomba","filtro","aquecedor"],u.s)))return B.h0
break A}if("sauna"===b){if(q.$1(A.a(["gerador","painel","termostato"],u.s)))return B.fz
break A}if("moveis"===b){t=u.s
if(q.$1(A.a(["assento","encosto","bra\xe7o","almofada","capa"],t)))return B.fI
if(q.$1(A.a(["p\xe9","tampo","cabeceira","estrado","base","haste","tecido","extensor","escada","grade de prote\xe7\xe3o"],t)))return B.fM}}return null},
fW(a,b,c){var t,s,r,q,p,o=B.a.l(a).toLowerCase()
if(o.length===0)return B.ad
t=A.lD(o,b,c)
if(t!=null)return t
if(A.fA(o))return B.fV
s=new A.fX(o)
for(r=0;r<47;++r){q=B.a4[r]
p=q.b
if(J.bs(q.a,s))return p}for(r=0;r<47;++r){q=B.a4[r]
p=q.b
if(J.bs(q.a,new A.fY(o)))return p}return B.ad},
mc(a){var t=a.toLowerCase(),s=new A.fJ(t),r=u.s
if(s.$1(A.a(["geladeira","freezer","frigobar","refrigerador","ar condicionado","ar-condicionado","split","evaporadora","condensadora","bebedouro"],r)))return B.bX
if(s.$1(A.a(["dreno","ralo","sif\xe3o","calha"],r)))return B.dD
if(s.$1(A.a(["controle"],r)))return B.bm
if(B.a.C(t,"chave"))return B.cb
if(s.$1(A.a(["fechadura","trinco","tranca","ferrolho","tranqueta"],r)))return B.b6
if(s.$1(A.a(["persiana","toldo"],r)))return B.dU
if(s.$1(A.a(["cortina","var\xe3o"],r)))return B.be
if(s.$1(A.a(["v\xe1lvula de descarga","acionamento","descarga","caixa acoplada","caixa de descarga"],r)))return B.bo
if(s.$1(A.a(["torneira","registro","misturador","ducha higi\xeanica"],r)))return B.cA
if(s.$1(A.a(["ventilador"],r)))return B.bn
if(B.a.C(t,"l\xe2mpada")||B.a.C(t,"lampada")||B.a.C(t,"interruptor"))return B.ct
if(s.$1(A.a(["gaveta","corredi\xe7a","trilho","roldana","correr"],r)))return B.ca
if(s.$1(A.a(["porta","folha","dobradi\xe7a","janela"],r)))return B.dh
return B.h},
mw(a){var t,s=a.toLowerCase(),r=new A.h4(s),q=new A.h2(s),p=u.s
if(r.$1(A.a(["porta-toalha","toalheiro","porta-papel","saboneteira","cabide","porta-shampoo"],p)))return A.a(["solto","torto","com ferrugem","faltando"],p)
if(B.b.A(B.H,new A.h1(s))||q.$1(A.a(["prateleira de vidro"],p)))return A.a(["quebrada","trincada","faltando","ressecada","com sujeira"],p)
if(A.fW(s,"","")===B.ab)return A.a(["manchado","rasgado","desfiado","pu\xeddo","desbotado","com mofo","faltando"],p)
if(B.b.m(B.e3,A.fW(s,"","")))return A.a(["lascado","trincado","quebrado","amassado","riscado","faltando"],p)
if(q.$1(A.a(["almofada","assento","encosto","bra\xe7o"],p)))return A.a(["rasgado","manchado","afundado","descosturado","com pelos de animais"],p)
if(q.$1(A.a(["tampo"],p)))return A.a(["riscado","manchado","lascado","trincado","descascando"],p)
if(r.$1(A.a(["gaveta"],p)))return A.a(["encostando nos trilhos","emperrada","sem puxador","com corredi\xe7a quebrada","com fundo solto"],p)
if(r.$1(A.a(["porta","folha"],p)))return A.a(["empenada","arrastando","sem puxador","com dobradi\xe7a solta","com marca de batida"],p)
if(r.$1(A.a(["trilho","roldana"],p)))return A.a(["emperrado","com roldana quebrada","empenado","com sujeira"],p)
if(r.$1(A.a(["tomada","interruptor"],p)))return A.a(["sem energia","solta","quebrada","sem espelho","com marca de queimado"],p)
if(r.$1(A.a(["l\xe2mpada","spot","plafon","lumin\xe1ria"],p)))return A.a(["n\xe3o acende","piscando","sem l\xe2mpada","com sujeira"],p)
if(r.$1(A.a(["torneira","registro","sif\xe3o","v\xe1lvula"],p)))return A.a(["vazando","solto","com ferrugem","sem acabamento"],p)
if(r.$1(A.a(["fechadura","ma\xe7aneta","trinco","tranca"],p)))return A.a(["solta","emperrada","sem chave","com ferrugem"],p)
if(r.$1(A.a(["puxador","dobradi\xe7a","corredi\xe7a"],p)))return A.a(["solto","quebrado","com ferrugem","faltando"],p)
if(r.$1(A.a(["prateleira","nicho"],p)))return A.a(["empenada","sem suporte","com marca de umidade","lascada"],p)
if(r.$1(A.a(["vidro","espelho"],p)))return A.a(["trincado","riscado","quebrado","com mancha","com pel\xedcula descolando"],p)
if(r.$1(A.a(["controle"],p)))return A.a(["sem pilhas","sem a tampa das pilhas","visor apagado","bot\xf5es gastos","carca\xe7a trincada"],p)
if(r.$1(A.a(["assento"],p)))return A.a(["solto","quebrado","com dobradi\xe7a quebrada","manchado"],p)
if(r.$1(A.a(["cuba","vaso","bacia","tanque"],p)))return A.a(["trincado","lascado","manchado","solto","com rejunte faltando"],p)
if(r.$1(A.a(["ralo"],p)))return A.a(["entupido","sem grelha","com mau cheiro","com ferrugem"],p)
if(r.$1(A.a(["porta-toalha","toalheiro","porta-papel","saboneteira","cabide"],p)))return A.a(["solto","torto","com ferrugem","faltando"],p)
t=r.$1(A.a(["grade","port\xe3o","portao","var\xe3o","varao","tranca","ferrolho","suporte","trilho","gancho","barra","corrim\xe3o","motor"],p))
r=A.a(["quebrado","solto","faltando","com mancha"],p)
if(t)r.push("com ferrugem")
r.push("sem funcionar")
return r},
jd(a,b,c){var t,s,r,q,p,o,n,m=u.N,l=A.a3(a.Q,m)
for(t=a.x,s=t.length,r=a.a,q=0;q<t.length;t.length===s||(0,A.o)(t),++q){p=t[q]
if(p.c===B.w)o=B.M.m(0,p.a)||B.N.m(0,r)
else o=!1
if(o&&!p.ok){o=a.cd(p,c)
n=A.B(o)
B.b.G(l,new A.L(o,n.i("b(1)").a(new A.ha()),n.i("L<1,b>")))}}if(l.length===0)for(t=b.x,s=t.length,r=b.a,q=0;q<t.length;t.length===s||(0,A.o)(t),++q){p=t[q]
if(p.c===B.w)o=B.M.m(0,p.a)||B.N.m(0,r)
else o=!1
if(o){o=p.d
n=A.B(o)
B.b.G(l,new A.L(o,n.i("b(1)").a(new A.hb()),n.i("L<1,b>")))}}m=A.a3(A.cM(l,m),m)
return m},
cn(a){var t,s,r,q,p,o,n=a.h(0,"_componentes")
if(!u.j.b(n))return A.a([],u.m)
t=A.a([],u.m)
for(s=J.z(n),r=u.f,q=u.N,p=u.X;s.k();){o=s.gn()
if(r.b(o))t.push(A.dl(o.M(0,q,p)))}s=u.bc
t=A.a3(new A.W(t,u.a0.a(new A.fu()),s),s.i("h.E"))
return t},
lW(a,b){var t,s,r=A.by(a,u.N,u.X),q=A.a([],u.d)
for(t=b.length,s=0;s<b.length;b.length===t||(0,A.o)(b),++s)q.push(b[s].aA())
r.j(0,"_componentes",q)
r.cg(0,new A.ft())
return r},
eL(a,b,c){var t=c>1
if(a==="n\xe3o funciona"){if(B.a.C(b.toLowerCase(),"l\xe2mpada"))return t?"que n\xe3o acendem":"que n\xe3o acende"
return t?"que n\xe3o funcionam":"que n\xe3o funciona"}if(a==="n\xe3o gela")return t?"que n\xe3o gelam":"que n\xe3o gela"
if(B.a.H(a,"ndo"))return a
return A.co(a,A.a5(b),t)},
iX(a){var t,s,r,q,p,o,n,m=A.E(u.N,u._)
for(t=a.length,s=0;s<a.length;a.length===t||(0,A.o)(a),++s){r=a[s].gab()
q=r.ax
p=A.B(q)
o=r.a.toLowerCase()+"|"+r.c+"|"+r.d+"|"+r.e+"|"+r.f+"|"+r.r+"|"+r.w+"|"+r.x+"|"+r.y+"|"+r.gak()+"|"+r.z+"|"+r.at+"|"+new A.L(q,p.i("b(1)").a(new A.fm()),p.i("L<1,b>")).I(0,",")
n=m.h(0,o)
m.j(0,o,n==null?r:n.c_(n.b+r.b))}t=m.$ti.i("ak<2>")
t=A.a3(new A.ak(m,t),t.i("h.E"))
return t},
d9(a8){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5=u.N,a6=u.eV,a7=A.E(a5,a6)
for(t=A.lB(A.iX(a8)),s=t.length,r=0;r<t.length;t.length===s||(0,A.o)(t),++r){q=t[r]
p=q.ax
o=A.B(p)
J.hf(a7.ao(q.a.toLowerCase()+"|"+q.c+"|"+q.d+"|"+q.e+"|"+q.r+"|"+q.w+"|"+q.x+"|"+q.y+"|"+q.gak()+"|"+q.z+"|"+q.at+"|"+new A.L(p,o.i("b(1)").a(new A.fD()),o.i("L<1,b>")).I(0,","),new A.fE()),q)}n=A.a([],u.bj)
m=A.E(a5,a6)
l=A.E(a5,u.S)
for(a5=new A.a9(a7,a7.r,a7.e,a7.$ti.i("a9<2>")),a6=u.s;a5.k();){t=a5.d
s=J.Q(t)
if(s.gq(t)>1&&s.a5(t,new A.fF())){B.b.p(n,A.a([A.l4(t)],a6))
continue}for(t=s.gt(t);t.k();){s=t.gn()
p=s.a
o=A.l1(p)
k=s.c
j=s.d
i=s.e
h=s.f
g=s.r
f=s.w
e=s.x
d=s.y
c=s.gak()
b=s.z
a=s.at
a0=s.ax
if(a0.length===0)p=""
else{a1=A.B(a0)
a1=p+"|"+new A.L(a0,a1.i("b(1)").a(new A.fG()),a1.i("L<1,b>")).I(0,",")
p=a1}a2=o+"|"+k+"|"+j+"|"+i+"|"+h+"|"+g+"|"+f+"|"+e+"|"+d+"|"+c+"|"+b+"|"+a+"|"+p
if(!m.T(a2)){l.j(0,a2,n.length)
B.b.p(n,B.c)}J.hf(m.ao(a2,new A.fH()),s)}}for(a5=new A.a2(m,m.$ti.i("a2<1,2>")).gt(0),a3=!1;a5.k();){a4=a5.d
t=a4.b
q=J.dg(t)
s=q.ax.length
p=a4.a
if(s===0){s=l.h(0,p)
s.toString
B.b.j(n,s,A.a([A.hy(t)],a6))}else{t=l.h(0,p)
t.toString
B.b.j(n,t,A.l3(q))
a3=!0}}a5=A.a([],a6)
for(a6=n.length,r=0;r<n.length;n.length===a6||(0,A.o)(n),++r)B.b.G(a5,n[r])
if(a5.length===0)return""
if(a3||B.b.A(a5,new A.fI())){a6=a5.length
if(a6<2)return B.b.gby(a5)
return B.b.I(B.b.aG(a5,0,a6-1),"; ")+"; e "+B.b.gaX(a5)}return A.bI(a5)},
l3(a){var t,s,r,q,p,o=a.ax,n=a.b-B.b.an(o,0,new A.eX(),u.S),m=a.a,l=A.a5(m),k=A.a([],u.s),j=n>0
if(j)k.push(A.hy(A.a([a.c0(B.cU,n)],u.m)))
for(t=o.length,s=0;s<o.length;o.length===t||(0,A.o)(o),++s){r=o[s]
q=r.a
if(j)q=A.ax(q,l)+" "+A.cp(r.b,m,q)
else{p=q===1?m:A.bJ(q,m,null,null)
q=p+" "+A.cp(r.b,m,q)}k.push(q)}return k},
hD(a){var t,s=a.toLowerCase()
for(t=0;t<13;++t)if(B.a.C(s,B.b4[t]))return t
return 100},
l1(a){var t,s,r="compartimento",q=a.toLowerCase()
if(B.b.A(B.H,B.a.gaF(q))||B.a.C(q,"prateleira"))return r
t=A.hD(a)
if(t<=1)return"estrutura"
if(t<=6)return"ferragem"
if(t<100)return r
s=a.toLowerCase()
if(B.a.C(s,"l\xe2mpada")||A.fA(s))return"ilumina\xe7\xe3o"
return"outros"},
lB(a){var t,s,r,q,p,o=A.E(u.N,u.S)
for(t=0;t<a.length;++t)o.ao(a[t].a.toLowerCase(),new A.f7(t))
s=A.a([],u.dC)
for(t=0;t<a.length;++t)s.push(t)
B.b.W(s,new A.f8(a,o))
r=A.a([],u.m)
for(q=s.length,p=0;p<s.length;s.length===q||(0,A.o)(s),++p){t=s[p]
if(!(t<a.length))return A.i(a,t)
r.push(a[t])}return r},
l4(a){var t,s,r,q,p=J.an(a),o=p.gF(a),n=p.an(a,0,new A.eY(),u.S),m=o.a,l=A.a5(m),k=A.hy(A.a([o.c1("",n)],u.m)),j=A.a([],u.s)
for(p=p.gt(a);p.k();){t=p.gn()
s=t.b
r=A.ax(s,l)
q=t.f
if(q.length!==0)t=q
else{t=t.d
t=B.b.m(B.h,t)?t:""}j.push(r+" "+A.eL(t,m,s))}return k+", "+A.bI(j)},
hy(a){var t,s,r,q,p,o,n,m,l=null,k=J.an(a),j=k.gF(a),i=k.an(a,0,new A.eT(),u.S),h=k.a5(a,new A.eU())?k.gF(a).a:"item",g=new A.eW(k.a5(a,new A.eV()),h,i),f=u.s,e=A.a([],f)
for(t=k.gt(a);t.k();){s=t.gn()
r=k.gq(a)
q=s.b
s=s.a
if(r===1)s=q===1?s:A.bJ(q,s,l,l)
else s=A.bJ(q,s,l,l)
e.push(s)}e=A.a([A.bI(e)],f)
t=j.y
if(t.length!==0)e.push(A.jf(t,h,i))
t=j.as
if(t.length!==0)e.push(A.mL(t))
t=j.c
if(t.length!==0)e.push(A.lu(t,h,i))
t=j.z
if(t.length!==0)e.push(t)
t=j.e
s=t==="completo"
if(s)e.push(g.$1("completo"))
r=j.d
if((B.b.m(B.h,r)?"":r).length!==0)e.push(g.$1(B.b.m(B.h,r)?"":r))
r=A.a([],f)
if(t.length!==0&&!s)r.push(g.$1(t))
t=j.r
if(t.length!==0)r.push(A.mI(t,i,j.w))
B.b.G(r,A.l5(j,i,g))
p=k.gq(a)===1&&j.Q.a>1?A.mJ(j):""
k=p.length===0
t=!k
o=t&&r.length===0&&j.ax.length===0&&j.at.length===0
n=e.length===1&&r.length!==0&&k?B.b.gF(e)+" "+B.b.bp(r,0):B.b.I(e," ")
k=A.a([t&&!o?n+" ("+p+")":n],f)
B.b.G(k,r)
k=B.b.I(k,", ")
f=o?": "+p:""
e=j.ax
if(e.length===0)m=""
else m=j.b===1?", "+A.cp(B.b.gF(e).b,j.a,1):", sendo "+A.mb(j)
e=j.at
e=e.length===0?"":" ("+e+")"
return k+f+m+e},
mL(a){var t=B.a.l(a),s=A.f("^\\d",!0,!1)
if(s.b.test(t))return"de "+t
return t},
mJ(a){var t,s,r,q=a.a,p=A.a5(q),o=A.a([],u.s)
for(t=a.Q,t=new A.a2(t,A.n(t).i("a2<1,2>")).gt(0);t.k();){s=t.d
r=s.b
o.push(A.ax(r,p)+" "+A.lM(s.a,q,r))}return A.bI(o)},
lM(a,b,c){var t=B.a.l(a),s=A.f("^(\\d|[A-Z]{2,}\\b)",!0,!1)
if(s.b.test(t))return"de "+t
return A.jf(t,b,c)},
mb(a){var t,s,r,q,p,o,n=A.a([],u.s)
for(t=a.ax,s=t.length,r=a.a,q=0;q<t.length;t.length===s||(0,A.o)(t),++q){p=t[q]
o=p.a
n.push(A.ax(o,A.a5(r))+" "+A.cp(p.b,r,o))}return A.bI(n)},
cp(a,b,c){var t,s,r,q,p,o,n,m,l,k=B.a.l(a)
if(k.length===0)return k
t=new A.fv(A.a5(b),c>1)
for(s=A.f("(\\s+e\\s+|,\\s*)",!0,!1).Z(0,k),s=new A.bf(s.a,s.b,s.c),r=u.F,q=0,p="";s.k();p=l){o=s.d
n=(o==null?r.a(o):o).b
m=n.index
l=A.c(t.$1(B.a.D(k,q,m)))
if(0>=n.length)return A.i(n,0)
l=p+l+A.c(n[0])
q=m+n[0].length}s=p+A.c(t.$1(B.a.K(k,q)))
return s.charCodeAt(0)==0?s:s},
lu(a,b,c){var t=a.toLowerCase()
if(t==="cromado"||t==="cromada")return A.co("cromado",A.a5(b),c>1)
return"de "+a},
j7(a,b){var t,s
if(b.length===0)return a
t=A.d9(b)
s=B.a.aB(B.a.l(a),A.f("[.;,\\s]+$",!0,!1),"")
if(s.length===0){if(0>=t.length)return A.i(t,0)
return t[0].toUpperCase()+B.a.K(t,1)+"."}return s+"; "+t+"."},
j3(a){var t,s,r,q,p,o,n,m,l,k,j,i,h,g=u.s,f=A.a([],g)
for(t=A.iX(a),s=t.length,r=0;r<t.length;t.length===s||(0,A.o)(t),++r){q=t[r]
p=A.a([],g)
if(q.bo(!0).length!==0){o=q.b
n=o>1
o=n?""+o+" ":""
m=q.a
n=n?A.cr(m):m
m=B.b.I(q.bo(!0),", ")
l=q.at
l=l.length===0?"":" ("+l+")"
p.push(o+n+" "+m+l)}for(o=q.ax,n=o.length,m=q.a,k=0;k<o.length;o.length===n||(0,A.o)(o),++k){j=o[k]
l=j.a
i=l>1
h=i?""+l+" ":""
i=i?A.cr(m):m
p.push(h+i+" "+A.cp(j.b,m,l))}o=q.x
if(o>0){o=o>1?""+o+" l\xe2mpadas queimadas":"l\xe2mpada queimada"
n=q.b>1?A.cr(m):m
p.push(o+" ("+n+")")}B.b.G(f,p)}return f},
mK(a){var t,s,r,q=B.a.bu(a)
if(q.length===0)return a
t=A.f("[\\s;,]+$",!0,!1).ag(q)
if(t==null)return a
s=B.a.bu(B.a.D(q,0,t.b.index))
if(s.length===0)r=""
else{r=A.f("[.!?]$",!0,!1)
r=r.b.test(s)?s:s+"."}return r},
mH(a,b,c){var t,s,r,q,p,o=B.a.l(a),n=b.length===0?"":A.d9(b),m=c.length===0?"":A.d9(c)
if(n===m)return o
t=n.length
if(t===0)return A.j7(o.length===0?"":A.mK(o),c)
s=B.a.a_(o.toLowerCase(),n.toLowerCase())
if(s<0)return null
r=B.a.D(o,0,s)
t=B.a.K(o,s+t)
q=A.f(";\\s*\\.",!0,!1)
t=A.F(r+m+t,q,".")
r=A.f(";\\s*$",!0,!1)
p=B.a.l(A.F(t,r,""))
if(p.length!==0){t=A.f("[.!?]$",!0,!1)
t=!t.b.test(p)}else t=!1
if(t)p+="."
t=p.length
if(t!==0){if(0>=t)return A.i(p,0)
p=p[0].toUpperCase()+B.a.K(p,1)}return p},
ar:function ar(a,b){this.a=a
this.b=b},
Z:function Z(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j
_.z=k
_.Q=l
_.as=m
_.at=n
_.ax=o},
fU:function fU(a){this.a=a},
m:function m(a,b,c,d,e,f,g,h){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h},
f9:function f9(a){this.a=a},
fa:function fa(a){this.a=a},
fX:function fX(a){this.a=a},
fY:function fY(a){this.a=a},
fJ:function fJ(a){this.a=a},
h4:function h4(a){this.a=a},
h2:function h2(a){this.a=a},
h3:function h3(a){this.a=a},
h1:function h1(a){this.a=a},
ha:function ha(){},
hb:function hb(){},
fu:function fu(){},
ft:function ft(){},
fm:function fm(){},
fD:function fD(){},
fE:function fE(){},
fF:function fF(){},
fG:function fG(){},
fH:function fH(){},
fI:function fI(){},
eX:function eX(){},
f7:function f7(a){this.a=a},
f8:function f8(a,b){this.a=a
this.b=b},
eY:function eY(){},
eT:function eT(){},
eU:function eU(){},
eV:function eV(){},
eW:function eW(a,b,c){this.a=a
this.b=b
this.c=c},
fv:function fv(a,b){this.a=a
this.b=b},
m5(a){A.C(a)
return a!=null&&B.a.C(a,"Canto ")},
j0(a){var t,s,r,q,p=a.toLowerCase(),o=new A.fq(p),n=A.cL(u.N)
for(t=B.eD.gV(),s=t.$ti,t=new A.aQ(t.a(),s.i("aQ<1>")),s=s.c;t.k();){r=t.b
if(r==null)r=s.a(r)
if(o.$1(r.b))n.p(0,r.a)}for(t=B.t.gV(),s=t.$ti,t=new A.aQ(t.a(),s.i("aQ<1>")),s=s.c;t.k();){r=t.b
if(r==null)r=s.a(r)
q=r.b
if(o.$1(q)&&!A.lv(p,q))n.p(0,"Defeito: "+r.a)}return n},
lx(a,b){var t,s,r,q=A.f("[a-z\xe0-\xfa]+|[,;.]",!0,!0).Z(0,B.a.D(a,0,b)),p=A.n(q)
p=A.dO(q,p.i("b(h.E)").a(new A.f5()),p.i("h.E"),u.N)
t=A.a3(p,A.n(p).i("h.E"))
for(q=A.B(t).i("c_<1>"),p=new A.c_(t,q),p=new A.K(p,p.gq(0),q.i("K<M.E>")),q=q.i("M.E");p.k();){s=p.d
if(s==null)s=q.a(s)
if(s==="sem")return!0
if(!B.jA.m(0,s)){r=$.jL()
s=r.b.test(s)}else s=!0
if(s)continue
return!1}return!1},
lv(a,b){return A.f("(?<![a-z\xe0-\xfa])("+b+")(?![a-z\xe0-\xfa])",!0,!0).Z(0,a).a5(0,new A.f6(a))},
lZ(a,b,c){var t,s,r,q,p=A.j0(c),o=u.eJ,n=o.i("W<h.E>"),m=A.cM(new A.W(new A.am(b,o),o.i("r(h.E)").a(new A.fw()),n),n.i("h.E"))
n=A.B(b)
o=n.i("W<1>")
t=A.cM(new A.W(b,n.i("r(1)").a(A.lY()),o),o.i("h.E")).a
o=u.s
n=A.a([],o)
for(s=A.ew(p,p.r,A.n(p).c),r=s.$ti.c;s.k();){q=s.d
if(q==null)q=r.a(q)
if(!m.m(0,q))n.push(q)}o=A.a([],o)
for(s=A.ew(m,m.r,A.n(m).c),r=s.$ti.c;s.k();){q=s.d
if(q==null)q=r.a(q)
if(!p.m(0,q))o.push(q)}return new A.dm(n,o,t>4?4:t,a)},
fz(a){var t,s,r,q=A.a([],u.s)
for(t=A.j0(a),t=A.ew(t,t.r,A.n(t).c),s=t.$ti.c;t.k();){r=t.d
if(r==null)r=s.a(r)
if(B.a.C(r,"Defeito: "))q.push(B.a.K(r,9))}return q},
mQ(a,b){var t,s,r,q,p=B.t.h(0,b)
if(p==null)return b
t=A.f("(?<![a-z\xe0-\xfa])("+p+")(?![a-z\xe0-\xfa])",!1,!0).ag(a)
if(t==null)return b
s=B.a.bl(a,A.f("[,;.]",!0,!1),t.b.index)
s=s<0?0:s+1
r=B.a.aS(a,A.f("[,;.]",!0,!1),t.ga8())
q=B.a.l(B.a.D(a,s,r<0?a.length:r))
return q.length===0?b:q},
fq:function fq(a){this.a=a},
f5:function f5(){},
f6:function f6(a){this.a=a},
dm:function dm(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
fw:function fw(){},
lw(a,b){var t,s=B.a.D(a,0,b),r=u.F,q=A.i6($.jG().Z(0,s),r)
if(q==null)return!1
t=A.i6($.jF().Z(0,s),r)
return t==null||t.b.index<q.b.index},
eC(a,b){return A.f("(?<![a-z\xe0-\xfa])("+b+")(?![a-z\xe0-\xfa])",!1,!0).Z(0,a).A(0,new A.eE(a))},
hP(a,b){var t,s,r,q,p=$.df(),o=p.b.test(b)
for(p=B.a.a3(a.toLowerCase(),A.f("[.;!?\\n]+",!0,!1)),t=p.length,s=0;s<p.length;p.length===t||(0,A.o)(p),++s){r=p[s]
if(B.a.l(r).length===0)continue
if(B.b.A(B.br,new A.h6(r)))return!0
q=$.df()
if(!q.b.test(r))if(o){q=$.hS()
q=!q.b.test(r)}else q=!1
else q=!0
if(q&&B.b.A(B.dB,new A.h7(r)))return!0}return!1},
mv(a,b){var t,s,r,q,p,o
if(A.hP(a,b))return!1
t=$.df()
s=t.b.test(b)
for(t=B.a.a3(a.toLowerCase(),A.f("[.;!?\\n]+",!0,!1)),r=t.length,q=0;q<t.length;t.length===r||(0,A.o)(t),++q){p=t[q]
if(B.a.l(p).length===0)continue
o=$.df()
if(!o.b.test(p))if(s){o=$.hS()
o=!o.b.test(p)}else o=!1
else o=!0
if(o&&B.b.A(B.bA,new A.h0(p)))return!0}return!1},
mx(a){var t,s=B.a.l(a),r=s.length
if(r===0)return"A cargo do locador: avaliar e reparar"
t=A.f("locador",!1,!1)
if(t.b.test(s))return s
if(0>=r)return A.i(s,0)
return"A cargo do locador: "+s[0].toLowerCase()+B.a.K(s,1)},
mz(a){var t=a.toLowerCase(),s=A.f("vazamento",!0,!1)
if(s.b.test(t))return"A cargo do locador: reparar o vazamento embutido e refazer o acabamento"
s=A.f("infiltra|umidade|mofo|bolor|salitre|efloresc\xean",!0,!1)
if(s.b.test(t))return"A cargo do locador: eliminar a infiltra\xe7\xe3o/umidade e refazer o acabamento"
s=A.f("telhad|telha|goteira|laje",!0,!1)
if(s.b.test(t))return"A cargo do locador: revisar o telhado/laje"
s=A.f("trinca|rachadura|fissura",!0,!1)
if(s.b.test(t))return"A cargo do locador: reparar trinca/rachadura e refazer o acabamento"
s=A.f("\\boc[oa]s?\\b|som\\s+cavo|solt[oa]|descolad|estufad|levantad",!0,!1)
if(s.b.test(t))return"A cargo do locador: refazer o assentamento do piso oco/solto"
s=A.f("recalque|estrutura|ferragem|desplacamento",!0,!1)
if(s.b.test(t))return"A cargo do locador: avaliar com profissional habilitado"
return null},
iK(a,b){var t,s,r,q
for(t=B.a.a3(a.toLowerCase(),A.f("[.;!?\\n]+",!0,!1)),s=t.length,r=0;r<t.length;t.length===s||(0,A.o)(t),++r){q=t[r]
if(B.a.l(q).length===0)continue
if(B.b.A(b,new A.eD(q)))return!0}return!1},
lT(a,b){if(A.iK(a,B.d5))return null
if(A.hP(a,b))return"manutencao"
if(A.iK(a,B.dl))return"desgaste"
return null},
eE:function eE(a){this.a=a},
h6:function h6(a){this.a=a},
h7:function h7(a){this.a=a},
h0:function h0(a){this.a=a},
eD:function eD(a){this.a=a},
mt(a,b,c,d,e){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f=A.a([],u.D)
for(t=a.length,s=0;s<a.length;a.length===t||(0,A.o)(a),++s){r=a[s]
q=b.h(0,r.a)
if(q==null)q=B.n
if(q.length===0)B.b.p(f,new A.aa(r,null,B.au,""))
for(p=q.length,o=0;o<q.length;q.length===p||(0,A.o)(q),++o){n=q[o]
m=c.h(0,n.a)
if(m==null)m=B.I
l=n.x
if(B.a.l(l).length===0)B.b.p(f,new A.aa(r,n,B.Q,""))
if(m.length===0)B.b.p(f,new A.aa(r,n,B.R,""))
k=A.lZ(n.Q,m,l)
for(j=k.a,i=j.length,h=0;h<j.length;j.length===i||(0,A.o)(j),++h)B.b.p(f,new A.aa(r,n,B.av,j[h]))
for(j=k.b,i=j.length,h=0;h<j.length;j.length===i||(0,A.o)(j),++h)B.b.p(f,new A.aa(r,n,B.aw,j[h]))
if(m.length!==0)j=!(!k.d||k.c>=4)
else j=!1
if(j)B.b.p(f,new A.aa(r,n,B.S,""+k.c+"/4"))
g=A.ja(l,e)
if(g!=null)B.b.p(f,new A.aa(r,n,B.G,"garantia "+A.hL(e)+' pede tudo novo: o texto diz "'+g+'". Confirme se \xe9 dano real ou troque'))
if(d!=null)for(l=A.hG(n,d,e),j=l.length,h=0;h<l.length;l.length===j||(0,A.o)(l),++h)B.b.p(f,new A.aa(r,n,B.G,l[h]))}}return f},
mu(a,b,c){var t,s,r,q,p,o,n,m,l,k=A.a([],u.D)
for(t=a.length,s=0;s<a.length;a.length===t||(0,A.o)(a),++s){r=a[s]
q=b.h(0,r.a)
if(q==null)q=B.n
p=q.length
o=0
for(;o<q.length;q.length===p||(0,A.o)(q),++o){n=q[o]
m=n.ch
l=!0
if(m!=="igual")if(m!=="aprovado")l=(m==="alterado"||m==="novo"||m==="reprovado")&&B.a.l(n.x).length!==0
if(!l)B.b.p(k,new A.aa(r,n,m==="alterado"||m==="novo"?B.Q:B.ax,""))
else{if(m==="alterado"||m==="novo"){m=c.h(0,n.a)
m=(m==null?B.I:m).length===0}else m=!1
if(m)B.b.p(k,new A.aa(r,n,B.ay,""))}}}return k},
af:function af(a,b){this.a=a
this.b=b},
aa:function aa(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
lL(a){return B.b.bk(B.ev,new A.fd(a),new A.fe())},
kk(a){var t,s,r,q,p,o,n,m,l,k,j,i,h=null
if(typeof a=="string")return new A.R(a,h,h,h,!1,h,h,B.c,B.c,B.c,B.c,h,B.L)
a.toString
u.P.a(a)
t=A.q(a.h(0,"valor"))
s=A.C(a.h(0,"texto"))
r=A.C(a.h(0,"plural"))
q=A.C(a.h(0,"genero"))
p=A.aR(a.h(0,"negativo"))
o=A.C(a.h(0,"dica"))
n=A.C(a.h(0,"embutido"))
m=u.g
l=m.a(a.h(0,"itens"))
if(l==null)l=B.f
k=u.N
l=J.Y(l,k)
j=m.a(a.h(0,"ambientes"))
j=J.Y(j==null?B.f:j,k)
i=m.a(a.h(0,"fora_de"))
i=J.Y(i==null?B.f:i,k)
m=m.a(a.h(0,"exceto"))
return new A.R(t,s,r,q,p===!0,o,n,l,j,i,J.Y(m==null?B.f:m,k),A.C(a.h(0,"frase")),A.fP(a.h(0,"esconde_se")))},
fP(a){var t
u.h.a(a)
t=a==null?B.u:a
return t.aa(0,new A.fR(),u.N,u.a)},
hN(a,b){var t,s,r,q,p
for(t=J.z(b);t.k();){s=t.gn()
r=s==="*"
if(r)q=!(!A.a4(a)||B.aj.m(0,A.w(A.c(a))))
else q=!1
if(q)return!0
q=s==="!"
if(q)p=!A.a4(a)||B.aj.m(0,A.w(A.c(a)))
else p=!1
if(p)return!0
if(!r&&!q&&A.a4(a)&&A.w(s)===A.w(A.c(a)))return!0}return!1},
iY(a,b){return a.gV().A(0,new A.fn(b))},
jV(b8){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2=A.q(b8.h(0,"id")),b3=A.q(b8.h(0,"rotulo")),b4=A.lL(A.C(b8.h(0,"tipo"))),b5=A.a([],u.p),b6=u.g,b7=b6.a(b8.h(0,"opcoes"))
b7=J.z(b7==null?B.f:b7)
while(b7.k())b5.push(A.kk(b7.gn()))
b7=A.aR(b8.h(0,"outro"))
t=A.C(b8.h(0,"frase"))
if(t==null)t="{v}"
s=A.C(b8.h(0,"frase_singular"))
r=A.C(b8.h(0,"sep"))
if(r==null)r=" "
q=A.C(b8.h(0,"sep_palavra"))
p=b6.a(b8.h(0,"embute"))
if(p==null)p=B.f
o=u.N
p=J.Y(p,o)
n=A.C(b8.h(0,"junta_igual"))
m=A.C(b8.h(0,"frase_junta"))
l=A.C(b8.h(0,"grupo"))
k=A.C(b8.h(0,"sep_grupo"))
j=A.C(b8.h(0,"juntar"))
if(j==null)j="lista"
i=A.aR(b8.h(0,"concorda"))
h=A.C(b8.h(0,"concorda_com"))
g=A.C(b8.h(0,"genero"))
f=A.aR(b8.h(0,"plural"))
e=u.h.a(b8.h(0,"textos"))
e=(e==null?B.u:e).M(0,o,o)
d=A.aR(b8.h(0,"sem_teste"))
c=A.C(b8.h(0,"unidade"))
b=A.C(b8.h(0,"plural_unidade"))
a=A.C(b8.h(0,"sufixo"))
if(a==null)a=""
a0=A.fP(b8.h(0,"depende"))
a1=A.fP(b8.h(0,"esconde_se"))
a2=b6.a(b8.h(0,"omite_se"))
a2=J.Y(a2==null?B.f:a2,o)
a3=A.aR(b8.h(0,"defeito"))
a4=A.C(b8.h(0,"alerta"))
a5=A.C(b8.h(0,"ajuda"))
b8.h(0,"padrao")
a6=A.aR(b8.h(0,"legado"))
a7=b6.a(b8.h(0,"itens"))
o=J.Y(a7==null?B.f:a7,o)
a7=A.C(b8.h(0,"paleta"))
if(a7==null)a7="tinta"
a8=A.a([],u.bq)
b6=b6.a(b8.h(0,"paleta_se"))
if(b6==null)b6=B.f
b6=J.Y(b6,u.P)
a9=b6.$ti
b6=new A.K(b6,b6.gq(0),a9.i("K<D.E>"))
a9=a9.i("D.E")
while(b6.k()){b0=b6.d
if(b0==null)b0=a9.a(b0)
b1=A.fP(b0.h(0,"se"))
b0=A.C(b0.h(0,"paleta"))
a8.push(new A.cR(b1,b0==null?"tinta":b0))}return new A.a7(b2,b3,b4,b5,b7===!0,t,s,r,q,p,n,m,l,k,j,i===!0,h,g,f===!0,e,d===!0,c,b,a,a0,a1,a2,a3===!0,a4,a5,o,a6===!0,a7,a8)},
k6(a,b,c){var t,s,r,q,p,o,n,m,l,k=new A.ds(),j=A.q(b.h(0,"nome"))
A.C(b.h(0,"icone"))
t=A.C(b.h(0,"sujeito"))
s=A.C(b.h(0,"genero"))
r=A.C(b.h(0,"concorda_com"))
q=k.$1(b.h(0,"aplica"))
p=k.$1(b.h(0,"palavras"))
o=A.a([],u.R)
for(n=J.Y(u.j.a(b.h(0,"campos")),u.P),m=n.$ti,n=new A.K(n,n.gq(0),m.i("K<D.E>")),m=m.i("D.E");n.k();){l=n.d
o.push(A.jV(l==null?m.a(l):l))}n=k.$1(b.h(0,"ordem_frase"))
k.$1(b.h(0,"dicas"))
return new A.a6(a,j,t,s,r,q,p,o,n,k.$1(b.h(0,"checklist")),c)},
m3(a,b){var t,s,r,q=B.eH.h(0,a)
if(q==null)return b
t=A.a([],u.v)
for(s=J.z(b);s.k();){r=s.gn()
if(!q.m(0,B.a.l(r.a).toLowerCase()))t.push(r)}return t},
k7(a){var t,s,r,q,p=u.P,o=p.a(B.j.am(a,null)),n=new A.dB(),m=n.$1(o.h(0,"paletas")),l=n.$1(o.h(0,"paletas_item"))
n=u.N
t=u.gY
s=p.a(o.h(0,"fichas")).aa(0,new A.dz(l),n,t)
p=u.h
r=p.a(o.h(0,"estados_oficiais"))
if(r==null)r=B.u
r.aa(0,new A.dA(),n,u.a)
p=p.a(o.h(0,"sinonimos"))
q=(p==null?B.u:p).M(0,n,n)
p=A.bm(o.h(0,"versao"))
p=p==null?null:B.e.S(p)
if(p==null)p=1
return new A.dy(p,m,s,q,A.E(n,t))},
lX(a,b,c){var t,s,r,q,p,o,n=A.f("\\s+\\d+$",!0,!1),m=A.w(A.F(b,n,""))
if(m.length===0)return c
for(t=0;t<2;++t){s=B.cu[t]
r=a.a1(s)
if(r==null||r.c!==B.m||A.a4(c.h(0,s)))continue
for(n=r.d,q=n.length,p=0;p<n.length;n.length===q||(0,A.o)(n),++p){o=n[p].a
if(A.w(o)===m){n=A.cK(u.N,u.X)
n.G(0,c)
n.j(0,s,o)
return n}}}return c},
mm(a,b){var t="acabamento",s=a.h(0,b),r=B.a.l(A.c(s==null?"":s))
if(r.length===0)return a
if(b==="acabamento_base"&&r!=="pintura"){s=A.by(a,u.N,u.X)
s.U(0,"pintura")
s.U(0,t)
s.U(0,"tinta")
s.U(0,"linha")
return s}if(b==="acabamento_madeira"&&r!=="pintado"&&!B.b.m(B.ep,r)){s=A.by(a,u.N,u.X)
s.U(0,"pintura")
s.U(0,"tinta")
s.U(0,"linha")
s.U(0,t)
return s}return a},
kY(b0,b1,b2){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3=null,a4=A.iN(b0,b1),a5=new A.bd(""),a6=u.N,a7=A.cL(a6),a8=A.cL(a6),a9=new A.eK(b0,b1)
for(a6=J.z(b0.gce()),t=b2.a,s=b2.$ti.i("4?");a6.k();){r=a6.gn()
if(a7.m(0,r))continue
q=b0.a1(r)
if(q==null||!b0.ai(q,b1))continue
if(q.go.A(0,new A.eF(b0,b1)))continue
p=q.ch
o=p!=null&&A.a4(b1.h(0,p))?A.a5(A.c(b1.h(0,p))):a4
n=A.iW(q,b1.h(0,r),o,b2)
if(n.length===0)continue
m=q.f
l=q.r
if(l!=null){k=b1.h(0,r)
if(!(typeof k=="number")){k=A.c(k==null?"":k)
j=B.a.l(A.F(k,",","."))
k=A.av(j,a3)
if(k==null)k=A.cQ(j)}k=k===1}else k=!1
if(k)m=l
if(q.c===B.m){i=B.a.l(A.c(b1.h(0,r)))
k=s.a(t.h(0,i.toLowerCase()))
k=q.a6(k==null?i:k)
h=k==null?a3:k.Q
if(h!=null)m=h}g=q.z
if(g!=null&&q.Q!=null&&a9.$1(g)&&A.w(A.c(b1.h(0,g)))===A.w(A.c(b1.h(0,r)))){r=q.Q
r.toString
a7.p(0,g)
if(q.ay){k=q.CW
n=A.co(n,k!=null?k==="f":a4,!0)}m=r}for(r=q.y,k=r.$ti,r=new A.K(r,r.gq(0),k.i("K<D.E>")),k=k.i("D.E");r.k();){f=r.d
if(f==null)f=k.a(f)
p=b0.a1(f)
if(p!=null&&a9.$1(f)){e=A.lK(p,b1.h(0,f),a4,b2)
if(e.length!==0)a7.p(0,f)}else e=""
d=e.length===0
c=d?"":", "+e
c=A.F(m,"{,"+f+"}",c)
d=d?"":" e "+e
d=A.F(c,"{e "+f+"}",d)
m=A.F(d,"{"+f+"}",e)}r=A.F(m,"{v}",n)
k=A.f("\\s+",!0,!1)
b=B.a.l(A.F(r,k," "))
if(b.length===0)continue
r=a5.a
if(r.length!==0){a=q.w
a0=q.x
if(a0!=null){k=B.a.l(n)
k=!A.h5(k," ",0)}else k=!1
if(k)a=a0
a1=q.as
if(a1!=null&&!a8.m(0,a1)){a0=q.at
a=a0==null?a:a0}r=a5.a=r+a}k=q.as
if(k!=null)a8.p(0,k)
a5.a=r+b}a6=a5.a
if(a6.length===0)return""
t=A.f("\\s+",!0,!1)
s=u.I
r=u.A
a2=B.a.l(A.ao(A.ao(A.ao(A.ao(A.F(a6.charCodeAt(0)==0?a6:a6,t," "),A.f("\\s+([,;.])",!0,!1),r.a(s.a(new A.eG())),a3),A.f("([,;])\\s*[,;]",!0,!1),r.a(s.a(new A.eH())),a3),A.f("\\bcom (massa corrida|textura projetada|textura|grafiato|reboco|chapisco) com pintura\\b",!0,!1),r.a(s.a(new A.eI())),a3),A.f("\\bna cor (inox|a\xe7o inox|inox escovado|a\xe7o escovado)\\b",!1,!1),r.a(s.a(new A.eJ())),a3))
s=A.f("^[,;]\\s*",!0,!1)
a6=A.F(a2,s,"")
t=A.f("\\s*[,;]+$",!0,!1)
a2=A.F(a6,t,"")
a6=a2.length
if(a6===0)return""
if(0>=a6)return A.i(a2,0)
a2=a2[0].toUpperCase()+B.a.K(a2,1)
a6=A.f("[.!?]$",!0,!1)
return!a6.b.test(a2)?a2+".":a2},
lK(a,b,c,d){var t,s=a.c
if(s===B.D)return A.iW(a,b,c,d)
if(s!==B.m)return""
t=B.a.l(A.c(b))
s=d.$ti.i("4?").a(d.a.h(0,t.toLowerCase()))
s=a.a6(s==null?t:s)
s=s==null?null:s.r
return s==null?"":s},
iW(a,b,a0,a1){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c=null
if(!A.a4(b))return""
switch(a.c.a){case 0:case 5:t=u.j.b(b)?A.lr(a,b):B.a.l(A.c(b))
if(A.w(t)==="padrao")return""
s=a1.$ti.i("4?").a(a1.a.h(0,t.toLowerCase()))
t=s==null?t:s
r=a.a6(t)
if((r==null?c:r.b)!=null){if(!a.ay){q=r.b
q.toString
return q}q=r.b
q.toString
t=q}if(a.ay){q=a.CW
p=q!=null?q==="f":a0
t=A.co(t,p,a.cx)}return t
case 1:q=u.s
o=A.a([],q)
n=J.z(u.j.b(b)?b:[b])
while(n.k()){m=n.gn()
if(A.a4(m)&&A.w(A.c(m))!=="padrao")o.push(B.a.l(A.c(m)))}o=A.a3(o,u.N)
B.b.W(o,new A.ff(new A.fi(a)))
q=A.a([],q)
for(n=o.length,l=0;l<o.length;o.length===n||(0,A.o)(o),++l){t=o[l]
k=a.a6(t)
k=k==null?c:k.b
q.push(k==null?t:k)}o=u.cc
j=A.a3(new A.W(q,u.bB.a(new A.fg()),o),o.i("h.E"))
return a.ax==="espaco"?B.b.I(j," "):A.bI(j)
case 2:return A.m2(b)
case 3:if(!u.f.b(b))return""
q=A.a([],u.aK)
for(o=b.gV(),o=o.gt(o);o.k();){n=o.gn()
k=n.b
i=typeof k=="number"
if(i)h=k
else{h=A.c(k==null?"":k)
g=B.a.l(A.F(h,",","."))
h=A.av(g,c)
if(h==null)h=A.cQ(g)}if(h!=null){if(i)h=k
else{h=A.c(k==null?"":k)
g=B.a.l(A.F(h,",","."))
h=A.av(g,c)
if(h==null)h=A.cQ(g)}h.toString
h=h>0}else h=!1
if(h){n=A.c(n.a)
if(!i){k=A.c(k==null?"":k)
g=B.a.l(A.F(k,",","."))
k=A.av(g,c)
if(k==null)k=A.cQ(g)}k.toString
q.push(new A.d(n,B.e.aY(k)))}}B.b.W(q,new A.fh(new A.fj(a)))
o=A.a([],u.s)
for(n=q.length,l=0;l<q.length;q.length===n||(0,A.o)(q),++l){k=q[l]
f=k.a
i=a.a6(f)
i=i==null?c:i.c
h=a.a6(f)
h=h==null?c:h.d
o.push(A.bJ(k.b,f,h,i))}return A.bI(o)
case 4:e=A.iU(b)
if(e==null)return""
q=a.cy
q=q.$ti.i("4?").a(q.a.h(0,e))
if(q==null)if(e==="sim")q="sim"
else q=e==="nao"?"n\xe3o":"sem teste"
return q
case 6:d=A.lA(b)
if(d==null)return""
q=a.dx
if(q!=null&&d===B.e.bq(d))return A.bJ(B.e.aY(d),q,a.CW,a.dy)
if(d===B.e.bq(d))t=""+B.e.aY(d)
else t=A.F(A.c(d),".",",")
return t+a.fr}},
lr(a,b){var t,s,r=A.a([],u.s)
for(t=J.z(b);t.k();){s=t.gn()
if(A.a4(s))r.push(B.a.l(A.c(s)))}B.b.W(r,new A.f0(new A.f1(a)))
return B.b.I(r," ")},
bI(a){var t=A.B(a),s=t.i("W<1>"),r=A.a3(new A.W(a,t.i("r(1)").a(new A.fO()),s),s.i("h.E"))
t=r.length
if(t===0)return""
if(t===1)return B.b.gF(r)
return B.b.I(B.b.aG(r,0,t-1),", ")+" e "+B.b.gaX(r)},
bJ(a,b,c,d){var t,s=c!=null?c==="f":A.a5(b)
if(a===1)t=b
else t=d==null?A.cr(b):d
return A.ax(a,s)+" "+t},
co(a,b,c){var t,s=B.a.l(a)
if(B.a.m(s," "))return s
t=b&&B.a.H(s,"o")?B.a.D(s,0,s.length-1)+"a":s
return c&&!B.a.H(t,"s")?t+"s":t},
m2(a){var t,s,r,q,p=u.f.b(a)
if(p){t=a.h(0,"nome")
s=B.a.l(A.c(t==null?"":t))}else s=B.a.l(A.c(a==null?"":a))
if(p){p=a.h(0,"marca")
r=B.a.l(A.c(p==null?"":p))}else r=""
if(s.length===0||A.w(s)===A.w("n\xe3o se aplica"))return""
q=new A.L(A.a(s.split(" "),u.s),u.dG.a(new A.fx()),u.e).I(0," ")
if(r.length===0||B.b.m(B.aF,A.w(r)))return q
return q+" da "+r},
j2(a,b){var t,s,r,q,p,o,n,m,l,k,j,i,h=A.a([],u.s),g=new A.fy(h)
for(t=b.x,s=t.length,r=b.d,q=b.b,p=0;p<t.length;t.length===s||(0,A.o)(t),++p){o=t[p]
n=o.a
m=a.h(0,n)
if(!A.a4(m)||!b.ai(o,a))continue
if(o.id)g.$1(m)
else{l=o.k1
if(l!=null&&A.ly(o,m))g.$1(l)
else if(o.c===B.m&&A.w(A.c(m))==="danificado"){k=B.a.C(n,"estado")
if(k)j=r==null?q:r
else{n=A.f("^Estado d[aoe]s? ",!1,!1)
j=A.jc(o.b,n,"",0)}n=o.CW
if(n!=null)i=n==="f"
else i=k?A.iN(b,a):A.a5(j)
g.$1(j.toLowerCase()+" "+A.co("danificado",i,o.cx))}}}return h},
ly(a,b){var t,s
if(a.c===B.ak)return A.iU(b)==="nao"
t=A.w(A.c(b))
s=a.a6(A.c(b))
s=s==null?null:s.e
if(s===!0)return!0
return t===A.w("n\xe3o funciona")||t===A.w("danificado")||t===A.w("danificada")},
dc(a){var t,s,r,q=A.E(u.N,u.X)
for(t=a.gV(),t=t.gt(t);t.k();){s=t.gn()
r=s.b
if(A.a4(r))q.j(0,s.a,r)}return B.j.aQ(q,null)},
aS(a){var t,s,r,q=B.a.l(a)
if(q.length===0)return A.E(u.N,u.X)
try{t=B.j.am(a,null)
q=u.N
s=u.X
q=u.f.b(t)?t.M(0,q,s):A.E(q,s)
return q}catch(r){if(A.dd(r) instanceof A.bQ)return A.E(u.N,u.X)
else throw r}},
a4(a){if(a==null)return!1
if(typeof a=="string")return B.a.l(a).length!==0
if(u.j.b(a))return J.bs(a,A.m7())
if(u.f.b(a))return a.gad().A(0,new A.fc())
return!0},
lA(a){var t,s
if(typeof a=="number")t=a
else{t=A.c(a==null?"":a)
s=B.a.l(A.F(t,",","."))
t=A.av(s,null)
if(t==null)t=A.cQ(s)}return t},
iU(a){var t
if(A.eZ(a))return a?"sim":"nao"
t=A.w(A.c(a==null?"":a))
if(t==="sim"||t==="true")return"sim"
if(t==="nao"||t==="false")return"nao"
if(t==="semteste")return"sem_teste"
return null},
iN(a,b){var t,s,r,q=a.e
if(q!=null)return q==="f"
t=a.f
if(t!=null){s=b.h(0,t)
if(A.a4(s)&&A.w(A.c(s))!=="padrao"){q=a.a1(t)
r=q==null?null:q.a6(A.c(s))
if((r==null?null:r.d)!=null)return r.d==="f"
return A.a5(A.c(s))}}q=a.d
if(q!=null)return A.a5(q)
return!1},
w(a){var t,s,r,q,p,o
for(t=B.a.l(a.toLowerCase()).split(""),s=t.length,r=0,q="";r<s;++r){p=t[r]
o=B.eC.h(0,p)
q+=o==null?p:o}t=A.f("\\s+",!0,!1)
return A.F(q.charCodeAt(0)==0?q:q,t," ")},
a_:function a_(a,b){this.a=a
this.b=b},
fd:function fd(a){this.a=a},
fe:function fe(){},
R:function R(a,b,c,d,e,f,g,h,i,j,k,l,m){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j
_.z=k
_.Q=l
_.as=m},
e5:function e5(a){this.a=a},
e6:function e6(a){this.a=a},
e4:function e4(a){this.a=a},
cR:function cR(a,b){this.a=a
this.b=b},
ei:function ei(a){this.a=a},
fR:function fR(){},
fQ:function fQ(){},
fn:function fn(a){this.a=a},
a7:function a7(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q,r,s,t,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j
_.z=k
_.Q=l
_.as=m
_.at=n
_.ax=o
_.ay=p
_.ch=q
_.CW=r
_.cx=s
_.cy=t
_.db=a0
_.dx=a1
_.dy=a2
_.fr=a3
_.fx=a4
_.fy=a5
_.go=a6
_.id=a7
_.k1=a8
_.k2=a9
_.k4=b0
_.ok=b1
_.p1=b2
_.p2=b3},
a6:function a6(a,b,c,d,e,f,g,h,i,j,k){var _=this
_.a=a
_.b=b
_.d=c
_.e=d
_.f=e
_.r=f
_.w=g
_.x=h
_.y=i
_.Q=j
_.as=k},
ds:function ds(){},
dv:function dv(a,b){this.a=a
this.b=b},
du:function du(){},
dt:function dt(){},
dx:function dx(a){this.a=a},
dw:function dw(a){this.a=a},
a8:function a8(a,b){this.a=a
this.b=b},
dy:function dy(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.d=c
_.f=d
_.r=$
_.w=e},
dE:function dE(){},
dB:function dB(){},
dC:function dC(){},
dz:function dz(a){this.a=a},
dA:function dA(){},
dD:function dD(a){this.a=a},
eK:function eK(a,b){this.a=a
this.b=b},
eF:function eF(a,b){this.a=a
this.b=b},
eG:function eG(){},
eH:function eH(){},
eI:function eI(){},
eJ:function eJ(){},
fi:function fi(a){this.a=a},
fl:function fl(a){this.a=a},
ff:function ff(a){this.a=a},
fg:function fg(){},
fj:function fj(a){this.a=a},
fk:function fk(a){this.a=a},
fh:function fh(a){this.a=a},
f1:function f1(a){this.a=a},
f2:function f2(a){this.a=a},
f0:function f0(a){this.a=a},
fO:function fO(){},
fx:function fx(){},
fy:function fy(a){this.a=a},
fc:function fc(){},
lz(a){var t=B.a.l(a).toLowerCase()
if(t.length===0)return t
return B.b.gF(B.a.a3(t,A.f("\\s+",!0,!1)))},
a5(a){var t,s=A.lz(a)
if(s.length===0)return!1
if(B.a.m(s,"-")){t=B.b.gF(s.split("-"))
if(B.a.C(s,"lava-lou"))return!0
if(B.jr.m(0,t))return!1
s=t}if(B.jz.m(0,s))return!0
if(B.jt.m(0,s))return!1
if(B.a.H(s,"\xe7\xe3o")||B.a.H(s,"s\xe3o")||B.a.H(s,"\xe7\xf5es")||B.a.H(s,"s\xf5es"))return!0
if(B.a.H(s,"\xe3o")||B.a.H(s,"\xf5es"))return!1
if(B.a.H(s,"dade")||B.a.H(s,"agem"))return!0
return B.a.H(s,"a")||B.a.H(s,"as")},
h_(a){var t,s,r,q,p=a.length
if(p===0)return a
t=a.toLowerCase()
s=!0
if(!B.jq.m(0,t)){r=A.f("^[A-Z0-9]{2,}$",!0,!1)
if(!r.b.test(a)){s=A.f("\\d",!0,!1)
s=s.b.test(a)}}if(s)return a
if(B.jv.m(0,t))return B.a.H(t,"x")?a:a+"s"
if(B.a.H(t,"s")||B.a.H(t,"x"))return a
if(t==="m\xe3o")return a+"s"
if(B.a.H(t,"\xe3o"))return B.a.D(a,0,p-2)+"\xf5es"
if(B.a.H(t,"m"))return B.a.D(a,0,p-1)+"ns"
if(B.a.H(t,"el"))return B.a.D(a,0,p-2)+"\xe9is"
if(B.a.H(t,"ol"))return B.a.D(a,0,p-2)+"\xf3is"
if(B.a.H(t,"al")||B.a.H(t,"ul"))return B.a.D(a,0,p-1)+"is"
s=B.a.H(t,"il")
if(s){r=A.f("[\xe1\xe9\xed\xf3\xfa\xe2\xea\xf4]",!0,!1)
q=B.a.D(t,0,t.length-2)
r=r.b.test(q)}else r=!1
if(r)return B.a.D(a,0,p-2)+"eis"
if(s)return B.a.D(a,0,p-1)+"s"
if(B.a.H(t,"r")||B.a.H(t,"z"))return a+"es"
return a+"s"},
cr(a){var t,s,r,q,p,o,n,m,l=B.a.a3(B.a.l(a),A.f("\\s+",!0,!1))
if(l.length===0||B.b.gF(l).length===0)return a
if(B.b.gF(l).toLowerCase()==="ar-condicionado"){t=A.a(["ares-condicionados"],u.s)
B.b.G(t,A.c3(l,1,null,A.B(l).c))
return B.b.I(t," ")}s=A.a([new A.fZ().$1(B.b.gF(l))],u.s)
r=A.c3(l,1,null,A.B(l).c).ci(0)
for(q=!0,p=0;p<r.length;++p){o=r[p]
n=o.toLowerCase()
if(B.jw.m(0,n)||B.a.C(o,"("))q=!1
if(p===r.length-1){t=A.f("(ad|id)[oa]$",!0,!1)
m=t.b.test(n)&&!q}else m=!1
B.b.p(s,q||m?A.h_(o):o)}return B.b.I(s," ")},
fZ:function fZ(){},
iZ(a,b){var t,s,r="Ar-condicionado e ventila\xe7\xe3o",q="TVs e eletr\xf4nicos",p=B.eE.h(0,a)
if(a!=="eletrodomestico"&&a!=="equipamento")return p
t=new A.fo(A.hC(b))
s=u.s
if(t.$1(A.a(["ventilador","climatizador","umidificador","exaustor"],s)))return A.a([r],s)
if(t.$1(A.a(["televisao","tv","monitor","projetor","soundbar","caixa de som","aparelho de som"],s)))return A.a([q],s)
if(t.$1(A.a(["ar condicionado","ar-condicionado","split"],s)))return A.a([r],s)
if(t.$1(A.a(["geladeira","refrigerador","freezer","frigobar","fogao","cooktop","forno","micro-ondas","microondas","lava","maquina de lavar","secadora","lava-loucas","coifa","depurador","adega","bebedouro"],s)))return A.a(["Eletrodom\xe9sticos e linha branca"],s)
if(t.$1(A.a(["liquidificador","batedeira","air fryer","airfryer","fritadeira","cafeteira","sanduicheira","mixer","ferro de passar","aspirador","processador","espremedor","chaleira eletrica","torradeira","grill","panela eletrica","panela de pressao eletrica","multicooker","secador","umidificador de ar"],s)))return A.a(["Eletroport\xe1teis e cozinha"],s)
if(t.$1(A.a(["roteador","impressora","computador"],s)))return A.a([q],s)
if(t.$1(A.a(["interfone","motor de portao","motor do portao"],s)))return A.a(["Seguran\xe7a e comunica\xe7\xe3o"],s)
return p},
kh(a){var t,s,r,q,p,o,n,m=u.P,l=m.a(B.j.am(a,null)),k=A.a([],u.gj)
for(m=J.Y(u.j.a(l.h(0,"marcas")),m),t=m.$ti,m=new A.K(m,m.gq(0),t.i("K<D.E>")),s=u.N,r=u.g,t=t.i("D.E");m.k();){q=m.d
if(q==null)q=t.a(q)
p=A.q(q.h(0,"n"))
o=r.a(q.h(0,"c"))
o=J.Y(o==null?B.f:o,s)
n=r.a(q.h(0,"a"))
n=J.Y(n==null?B.f:n,s)
q=A.aR(q.h(0,"e"))
k.push(new A.at(p,o,n,q===!0))}return new A.dP(k)},
hC(a){var t,s,r,q,p,o="aaaaaeeeeiiiiooooouuuucn"
for(t=new A.cS(B.a.l(A.q(a).toLowerCase())),s="";t.k();s=p){r=A.S(t.d)
q=B.a.a_("\xe1\xe0\xe2\xe3\xe4\xe9\xe8\xea\xeb\xed\xec\xee\xef\xf3\xf2\xf4\xf5\xf6\xfa\xf9\xfb\xfc\xe7\xf1",r)
if(q>=0){if(!(q<24))return A.i(o,q)
p=o[q]}else p=r
p=s+p}return s.charCodeAt(0)==0?s:s},
at:function at(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
fo:function fo(a){this.a=a},
fp:function fp(a){this.a=a},
dP:function dP(a){this.a=a},
dR:function dR(a){this.a=a},
dS:function dS(a,b){this.a=a
this.b=b},
dT:function dT(a){this.a=a},
dU:function dU(a){this.a=a},
dV:function dV(){},
i5(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q,r,s){return new A.a1(j,a,l,p,k,o,d,h,e,m,s,b,n,i,f,g,r,c,q)},
az:function az(a,b,c,d,e,f){var _=this
_.a=a
_.c=b
_.d=c
_.f=d
_.r=e
_.w=f},
a1:function a1(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q,r,s){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j
_.z=k
_.Q=l
_.as=m
_.at=n
_.ax=o
_.ay=p
_.ch=q
_.CW=r
_.cx=s},
aC:function aC(a,b,c,d){var _=this
_.c=a
_.d=b
_.a=c
_.b=d},
ki(a){var t=u.P,s=t.a(B.j.am(a,null)),r=new A.dY(),q=new A.e0(),p=t.a(s.h(0,"ambientes")).aa(0,new A.dX(r,q,new A.dZ(q)),u.N,u.cm)
return new A.dW(r.$1(u.j.a(s.h(0,"itens_padrao"))),q.$1(s.h(0,"subitens_opcionais_padrao")),p)},
hq(a){var t,s,r,q,p,o,n,m="aaaaaeeeeiiiiooooouuuuc"
for(t=a.toLowerCase().split(""),s=t.length,r=0,q="";r<s;++r,q=n){p=t[r]
o=B.a.a_("\xe1\xe0\xe2\xe3\xe4\xe9\xe8\xea\xeb\xed\xec\xee\xef\xf3\xf2\xf4\xf5\xf6\xfa\xf9\xfb\xfc\xe7",p)
if(o<0)n=p
else{if(!(o<23))return A.i(m,o)
n=m[o]}n=q+n}t=A.f("[^a-z0-9]+",!0,!1)
return B.a.l(A.F(q.charCodeAt(0)==0?q:q,t," "))},
ih(a){var t=a==null?"":a,s=t.toLowerCase()
if(s.length===0)return null
if(B.a.m(s,"port\xe3o")||B.a.m(s,"portao"))return"port\xe3o"
if(B.a.m(s,"teto")||B.a.m(s,"cobertura")||B.a.m(s,"forro"))return"teto"
if(B.a.m(s,"parede")||B.a.m(s,"muro"))return"parede"
if(B.a.m(s,"piso")||B.a.m(s,"cal\xe7ada"))return"piso"
if(B.a.m(s,"janela"))return"janela"
if(B.a.C(s,"porta"))return"porta"
return null},
as:function as(a,b){this.a=a
this.b=b},
bV:function bV(a,b){this.a=a
this.b=b},
dW:function dW(a,b,c){this.a=a
this.b=b
this.c=c},
dY:function dY(){},
e0:function e0(){},
dZ:function dZ(a){this.a=a},
e_:function e_(a){this.a=a},
dX:function dX(a,b,c){this.a=a
this.b=b
this.c=c},
e1:function e1(a){this.a=a},
ma(a){return B.jp.m(0,B.b.bk(B.a.a3(A.mB(B.a.l(a)),A.f("[^a-z]+",!0,!1)),new A.fB(),new A.fC()))?4:1},
fB:function fB(){},
fC:function fC(){},
ax(a,b){if(a<0||a>10)return""+a
if(b&&a===1)return"uma"
if(b&&a===2)return"duas"
if(!(a>=0&&a<11))return A.i(B.U,a)
return B.U[a]},
kZ(a,b,c){var t
if(!B.b.m(B.q,a)&&!B.b.m(B.d8,a))return a
if(a==="novo"||a==="danificado"){t=b?B.a.D(a,0,a.length-1)+"a":a
return c?t+"s":t}return a},
hB(a){var t=a.length
if(t===0)t=a
else{if(0>=t)return A.i(a,0)
t=a[0].toUpperCase()+B.a.K(a,1)}return t},
kt(a){var t,s,r,q,p,o=A.a3(a,u.fz)
B.b.W(o,new A.en())
t=A.a([],u.db)
for(s=o.length,r=0;r<o.length;o.length===s||(0,A.o)(o),++r){q=o[r]
p=q.a
t.push(new A.cc(A.f("(?<![\\p{L}\\p{N}])"+A.bq(p)+"(?![\\p{L}\\p{N}])",!1,!0),p.toLowerCase(),q.b))}$.ht=t},
kr(a){return a.length>1&&a===a.toUpperCase()&&a!==a.toLowerCase()},
ks(a){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e=A.a([],u.s)
for(t=$.ht,s=t.length,r=u.I,q=u.A,p=a,o=0;o<t.length;t.length===s||(0,A.o)(t),++o){n={}
m=t[o]
n.a=n.b=null
l=m.b
n.b=l
k=n.a=m.c
j=k.toLowerCase()
i=B.a.a_(j,l)
h=B.b.gF(k.split(" "))
if(0>=k.length)return A.i(k,0)
g=k[0]
if(g!==g.toLowerCase())f=!(h.length>1&&h===h.toUpperCase()&&h!==h.toLowerCase())
else f=!1
p=A.ao(p,m.a,q.a(r.a(new A.em(n,i,p,j,f,h,e))),null)}return new A.cb(e,p)},
ej:function ej(a,b,c){this.a=a
this.b=b
this.c=c},
e9:function e9(){},
eb:function eb(a,b){this.a=a
this.b=b},
ec:function ec(a){this.a=a},
ed:function ed(a){this.a=a},
ee:function ee(a){this.a=a},
ef:function ef(){},
eg:function eg(){},
eh:function eh(){},
ea:function ea(){},
en:function en(){},
em:function em(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
km(a,b,c,d,e,f,g,h,i){return new A.bA(a,b,c,d,e,g,f,i==null?e:i,h)},
j8(a,b){var t,s,r,q=u.N
q=A.E(q,q)
for(t=0;t<a.length;t=s){s=t+1
r=b.h(0,a[t].a)
q.G(0,A.mq(s,r==null?B.n:r))}return q},
mq(a,b){var t,s,r,q,p,o,n,m=u.N,l=A.E(m,m),k=A.E(m,u.S)
for(m=b.length,t=""+a+".",s=0,r=0;r<b.length;b.length===m||(0,A.o)(b),++r){q=b[r]
p=q.as
if(p==null){++s
l.j(0,q.a,t+s)}else{o=k.h(0,p)
n=(o==null?0:o)+1
k.j(0,p,n)
p=l.h(0,p)
if(p==null)p=t+s
l.j(0,q.a,p+"."+n)}}return l},
lE(a){return A.f("(?<![a-z\xe0-\xfa])("+a+")(?![a-z\xe0-\xfa])",!1,!0)},
mP(a,b){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f=B.t.h(0,b)
if(f==null)return b
t=A.f("(?<![a-z\xe0-\xfa])("+f+")(?![a-z\xe0-\xfa])",!1,!0).ag(a)
if(t==null)return b
s=new A.hc(a)
r=t.b
q=r.index
p=s.$2(q,",;.")
p=p<0?0:p+1
o=B.a.a3(B.a.D(a,p,q),A.f("\\s+",!0,!1))
n=A.B(o)
m=n.i("r(1)").a(new A.hd())
if(p>0&&new A.W(o,m,n.i("W<1>")).a5(0,new A.he())){o=p-1
l=s.$2(o,";.")
l=l<0?0:l+1
if(q-l<=180)p=l
else{k=s.$2(o,",;.")
p=k<0?0:k+1}}j=a.length
for(o=[",",";","."],n=o.length,i=0;i<n;++i){h=B.a.aS(a,o[i],q+r[0].length)
if(h>=0&&h<j)j=h}g=B.a.l(B.a.D(a,p,j))
return g.length===0?b:g},
hH(a){var t,s,r,q,p
for(t=$.jI(),s=t.length,r=0;r<t.length;t.length===s||(0,A.o)(t),++r){q=t[r]
p=q.a
if(q.b.b.test(a))return p}return null},
iL(a,b,c){var t=B.t.h(0,a),s=t==null?null:A.f("(?<![a-z\xe0-\xfa])("+t+")(?![a-z\xe0-\xfa])",!1,!0).ag(b),r=A.hH(s==null?"":B.a.D(b,0,s.b.index))
if(r==null)r=A.hH(c)
return r==null?A.hH(b):r},
hM(a,b,c){var t,s,r,q,p="Fazer pintura",o="Fazer reparo",n="Trocar torneira",m=A.jb(c.length===0?a:c,b)
if(m!=null)return m
t=c.toLowerCase()
s=A.iL(a,t,b)
r=B.a.m(t,"espelho")?"Trocar o espelho":"Trocar o vidro"
if("descascado"===a)return p
if("mancha"===a)return s==null||s==="pintado"?p:o
if("sujeira"===a)return"Fazer faxina"
if("quebrado"===a){if(s==="vidro")return r
if(s==="torneira")return n
return"Fazer substitui\xe7\xe3o"}if("n\xe3o funciona"===a){if(s!=="lampada"){q=A.f("n[a\xe3]o acende|queimad",!0,!1)
q=q.b.test(t)}else q=!0
if(q)return"Trocar a l\xe2mpada"
if(s==="torneira")return n
return o}if("vazamento"===a)return s==="torneira"?n:o
if("umidade"===a)return s==null||s==="pintado"?"Fazer reparo (verificar infiltra\xe7\xe3o) e pintura":"Fazer reparo (verificar infiltra\xe7\xe3o)"
if("furo"===a||"trinca"===a){if(s==="vidro")return r
if(s==="revestimento")return"Trocar as pe\xe7as danificadas"
return s==="pintado"?"Fazer reparo e pintura":o}if("risco"===a)return s==="pintado"?p:o
return o},
my(a,b,c){var t=a.toLowerCase(),s=b.toLowerCase(),r=A.fz(s),q=A.iL(r.length===0?"":B.b.gF(r),s,c),p=!1
if(B.a.m(t,"l\xe2mpada"))if(q!=="lampada"){p=A.f("l[a\xe2]mpada|n[a\xe3]o acende|queimad",!0,!1)
p=!p.b.test(s)}if(p)return A.aZ(b,c)
if(B.a.m(t,"pintura")&&B.jy.m(0,q))return A.aZ(b,c)
return a},
lS(a){var t,s
if(!B.a.C(a,"Defeito: "))return""
t=B.a.l(B.a.K(a,B.a.a_(a,":")+1)).toLowerCase()
s=A.fz(t)
return s.length===0?t:B.b.gF(s)},
iJ(a){var t,s=A.f("\\(ver foto\\)",!0,!1)
s=A.F(a.toLowerCase(),s,"")
t=A.f("^(uma?|duas?|\\d+)\\s+",!0,!1)
return B.a.l(A.F(s,t,""))},
mG(b8,b9,c0,c1,c2){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3="_reparos",b4="descricao",b5="Fazer faxina",b6=A.j8(b8,b9),b7=A.a([],u.az)
for(t=b8.length,s=u.j,r=u.s,q=u.N,p=u.f,o=u.X,n=0;n<b8.length;b8.length===t||(0,A.o)(b8),++n){m=b8[n]
l=b9.h(0,m.a)
if(l==null)l=B.n
k=l.length
j=0
for(;j<l.length;l.length===k||(0,A.o)(l),++j){i=l[j]
h=A.aS(i.at)
g=p.b(h.h(0,b3))?p.a(h.h(0,b3)).M(0,q,o):B.a9
f=A.cL(q)
e=new A.h8(A.a([],r),g,c2,b7,b6,i,m)
d=i.ch
if(d==="reprovado"&&B.a.l(i.x).length!==0){d=i.x
e.$3(d,A.aZ(d,i.c),"revistoria")}else if(d==="alterado"||d==="novo"){d=i.x
if(B.a.l(d).length!==0){c=i.cx
if(c.length===0)c=A.aZ(d,i.c)
e.$3(d,i.CW==="manutencao"?A.mx(c):c,"saida")}}else if(i.ax==null&&i.ay.length===0)for(d=i.x,b=A.fz(d),a=b.length,a0=i.c,a1=0;a1<b.length;b.length===a||(0,A.o)(b),++a1){a2=b[a1]
f.p(0,a2)
a3=A.mP(d,a2)
e.$4$antigo(a3,A.hM(a2,a0,a3),"texto",A.mQ(d,a2))}a4=h.h(0,"_defeitos")
if(s.b(a4))for(d=J.hW(a4,p),b=J.z(d.a),d=d.$ti,a=new A.be(b,d.i("be<1>")),d=d.c,a0=i.c;a.k();){a5=d.a(b.gn())
a6=a5.h(0,b4)
a7=B.a.l(A.c(a6==null?"":a6))
a5=a5.h(0,"reparo")
a8=B.a.l(A.c(a5==null?"":a5))
if(a7.length!==0)e.$3(a7,a8.length===0?A.aZ(a7,a0):A.my(a8,a7,a0),"ia")}for(d=A.j3(A.cn(h)),b=d.length,a=i.c,a1=0;a1<d.length;d.length===b||(0,A.o)(d),++a1){a2=d[a1]
e.$3(a2,A.aZ(a2,a),"componente")}if(c1!=null&&h.gL(h))for(d=A.j2(h,c1.aR(a)),b=d.length,a1=0;a1<d.length;d.length===b||(0,A.o)(d),++a1){a2=d[a1]
e.$3(a2,A.aZ(a2,a),"ficha")}d=i.a
b=c0.h(0,d)
if(b==null)b=B.I
a0=b.length
a1=0
for(;a1<b.length;b.length===a0||(0,A.o)(b),++a1){a9=b[a1]
if(a9==null||!B.a.C(a9,"Defeito: "))continue
b0=A.lS(a9)
if(f.m(0,b0))continue
a2=B.a.l(B.a.K(a9,B.a.a_(a9,":")+1))
e.$3(a2+" (ver foto)",A.hM(b0,a,a2),"foto")}b1=h.h(0,"_reparos_manuais")
if(s.b(b1))for(b=A.i4(J.hW(b1,p),0,p),a=J.z(b.a),a0=b.b,b=new A.aG(a,a0,A.n(b).i("aG<1>"));b.k();){a5=b.c
a5=a5>=0?new A.d(a0+a5,a.gn()):A.ay(A.aj())
a2=a5.b
a6=a2.h(0,b4)
a7=B.a.l(A.c(a6==null?"":a6))
if(a7.length===0)continue
a6=b6.h(0,d)
if(a6==null)a6=""
b2=a2.h(0,"reparo")
b2=A.c(b2==null?"Fazer reparo":b2)
B.b.p(b7,new A.bA(a6,m,i,a7,b2,"manual","manual:"+a5.a,b2,!1))}}}for(t=A.i4(b8,0,u.r),s=J.z(t.a),r=t.b,t=new A.aG(s,r,A.n(t).i("aG<1>"));t.k();){q=t.c
q=q>=0?new A.d(r+q,s.gn()):A.ay(A.aj())
m=q.b
if(m.r!==!0)continue
p=m.a
o=m.w
if(o.length===0)o="Realizar faxina completa no ambiente e em todos os seus itens."
B.b.p(b7,new A.bA(""+(q.a+1),m,new A.a1("faxina:"+p,p,"Faxina",1,"","","","","",-1,!1,!1,null,"",null,"","","",""),o,b5,"faxina","faxina",b5,!1))}return b7},
jb(a,b){var t,s,r,q,p,o=a.toLowerCase()
if(B.a.m(o,"l\xe2mpada")||B.a.m(o,"lampada"))return null
t=A.f("ferrugem|enferrujad|oxida",!1,!1)
if(t.b.test(o)){t=A.f("torneira|registro|misturador|puxador|dobradi|fechadura|ma[c\xe7]aneta|trinco|sif[a\xe3]o|ralo|grelha|parafuso|ferragem|tranca|ferrolho|chuveiro|ducha|porta-toalha|porta-papel|saboneteira|cabide|toalheiro|acess[o\xf3]rio|v[a\xe1]lvula|engate|flex[i\xed]vel|corredi|roldana|metais",!1,!1)
t=t.b.test(o+" "+b)}else t=!1
if(t)return"Fazer substitui\xe7\xe3o"
for(t=$.jJ(),s=t.length,r=0;r<t.length;t.length===s||(0,A.o)(t),++r){q=t[r]
p=q.b
if(q.a.b.test(o))return p}return null},
aZ(a,b){var t,s=A.jb(a,b)
if(s!=null)return s
t=A.fz(a.toLowerCase())
if(t.length!==0)return A.hM(B.b.gF(t),b,a)
if(B.a.m(a.toLowerCase(),"faltando"))return"Fazer substitui\xe7\xe3o"
return"Fazer reparo"},
mA(a,b,c,d){var t,s,r,q,p,o="_reparos_manuais",n=u.j,m=u.d
if(n.b(a.h(0,o))){m=A.a([],m)
for(n=J.z(n.a(a.h(0,o))),t=u.f,s=u.N,r=u.X;n.k();){q=n.gn()
if(t.b(q))m.push(A.hn(q,s,r))}p=m}else p=A.a([],m)
if(c==null){n=b==null?"":b
B.b.p(p,A.G(["descricao",n,"reparo",d==null?"Fazer reparo":d],u.N,u.X))}else{n=p.length
if(c<n){m=b==null
if(m&&d==null)B.b.bp(p,c)
else{if(c>>>0!==c)return A.i(p,c)
n=A.by(p[c],u.N,u.X)
if(!m)n.j(0,"descricao",b)
if(d!=null)n.j(0,"reparo",d)
B.b.j(p,c,n)}}}n=A.by(a,u.N,u.X)
n.j(0,o,p)
return n},
bA:function bA(a,b,c,d,e,f,g,h,i){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i},
hc:function hc(a){this.a=a},
hd:function hd(){},
he:function he(){},
h8:function h8(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
h9:function h9(a){this.a=a},
mC(a){var t
switch(B.a.l(A.c(a==null?"":a)).toLowerCase()){case"em_revisao":t=B.jB
break
case"liberada":t=B.jC
break
case"em_contestacao":t=B.jD
break
case"encerrada":t=B.jE
break
default:t=null
break}return t},
lU(a){var t
switch(a.a){case 0:t="em_revisao"
break
case 1:t="liberada"
break
case 2:t="em_contestacao"
break
case 3:t="encerrada"
break
default:t=null}return t},
ml(a){var t,s,r,q,p,o,n,m,l,k,j,i,h,g="vistoria_id",f="codigo_rv",e="liberada_pela_ia",d=u.j
if(d.b(a))t=a
else t=u.f.b(a)&&d.b(a.h(0,"itens"))?d.a(a.h(0,"itens")):B.f
d=A.a([],u.eq)
for(s=J.z(t),r=u.f,q=u.N,p=u.X;s.k();){o=s.gn()
if(r.b(o)){n=o.h(0,g)
n=(n==null?"":B.a.l(A.c(n))).length!==0}else n=!1
if(n){n=o.M(0,q,p)
m=n.a
n=n.$ti.i("4?")
l=n.a(m.h(0,g))
l=l==null?"":B.a.l(A.c(l))
k=n.a(m.h(0,f))
if(k==null)k=n.a(m.h(0,"codigo"))
if((k==null?"":B.a.l(A.c(k))).length===0)k=null
else{k=n.a(m.h(0,f))
if(k==null)k=n.a(m.h(0,"codigo"))
k=k==null?"":B.a.l(A.c(k))}j=A.mC(n.a(m.h(0,"situacao")))
i=n.a(m.h(0,"liberada_em"))
i=A.i2(i==null?"":B.a.l(A.c(i)))
i=i==null?null:i.bs()
h=J.P(n.a(m.h(0,e)),!0)||J.P(n.a(m.h(0,e)),"true")
m=n.a(m.h(0,"refazer_pendentes"))
if(typeof m=="number")n=B.e.S(m)
else{n=A.av(m==null?"":B.a.l(A.c(m)),null)
if(n==null)n=0}d.push(new A.cU(l,k,j,i,h,n))}}return d},
mk(a2,a3){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0="vistoria_id",a1=u.j
if(a1.b(a2))t=a2
else t=u.f.b(a2)&&a1.b(a2.h(0,"itens"))?a1.a(a2.h(0,"itens")):B.f
s=A.a([],u.aD)
for(a1=J.z(t),r=u.cH,q=u.N,p=u.X,o=u.f;a1.k();){n=a1.gn()
if(!o.b(n))continue
m=n.M(0,q,p)
l=m.$ti.i("4?").a(m.a.h(0,"situacao"))
l=l==null?"":B.a.l(A.c(l))
k=l.toLowerCase()
if(k.length!==0&&k!=="pendente")continue
l=A.cK(q,p)
l.G(0,m)
l.j(0,"estado",null)
j=l.h(0,"item_id")
i=j==null?"":B.a.l(A.c(j))
j=l.h(0,"id")
if(j==null)j=l.h(0,"refazer_id")
j=j==null?"":B.a.l(A.c(j))
h=l.h(0,a0)
if((h==null?"":B.a.l(A.c(h))).length===0)h=a3
else{h=l.h(0,a0)
h=h==null?"":B.a.l(A.c(h))}g=l.h(0,"ambiente_id")
g=g==null?"":B.a.l(A.c(g))
f=l.h(0,"ambiente")
if(f==null)f=l.h(0,"ambiente_nome")
f=f==null?"":B.a.l(A.c(f))
e=i.length===0?null:i
d=l.h(0,"item")
if(d==null)d=l.h(0,"item_nome")
d=d==null?"":B.a.l(A.c(d))
c=l.h(0,"motivo")
c=c==null?"":B.a.l(A.c(c))
b=l.h(0,"em")
if(b==null)b=l.h(0,"criado_em")
b=A.i2(b==null?"":B.a.l(A.c(b)))
b=b==null?null:b.bs()
a=A.k5(B.co,r)
l=l.h(0,"estado")
l=a.h(0,l==null?"":B.a.l(A.c(l)))
if(l==null)l=B.F
if(j.length!==0)B.b.p(s,new A.ba(j,h,g,f,e,d,c,b,l))}return s},
mj(a,b){var t,s,r,q,p,o,n,m=u.N,l=A.E(m,m),k=new A.fN(l)
for(m=a.length,t=A.n(b).i("ak<2>"),s=0;s<a.length;a.length===m||(0,A.o)(a),++s){r=a[s]
q=r.e
if(q==null){q=b.h(0,r.c)
if(q==null)q=B.n
p=q.length
o=r.r
n=0
for(;n<q.length;q.length===p||(0,A.o)(q),++n)k.$2(q[n].a,o)}else{p=b.h(0,r.c)
if(p==null)p=B.n
if(B.b.A(p,new A.fL(r))||new A.ak(b,t).A(0,new A.fM(r)))k.$2(q,r.r)}}return l},
ms(a){var t=A.B(a)
return new A.W(a,t.i("r(1)").a(new A.fV()),t.i("W<1>")).gq(0)},
bc:function bc(a,b){this.a=a
this.b=b},
cU:function cU(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
aF:function aF(a,b){this.a=a
this.b=b},
ba:function ba(a,b,c,d,e,f,g,h,i){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i},
fN:function fN(a){this.a=a},
fL:function fL(a){this.a=a},
fM:function fM(a){this.a=a},
fK:function fK(a){this.a=a},
fV:function fV(){},
mn(){var t,s=new A.fS()
if(typeof s=="function")A.ay(A.di("Attempting to rewrap a JS function."))
t=function(a,b){return function(c,d){return a(b,c,d,arguments.length)}}(A.kV,s)
t[$.hQ()]=s
v.G.rvDominio=t},
f4(a,b){var t
if(typeof a=="number")t=B.e.S(a)
else{t=A.av(a==null?"":A.c(a),null)
if(t==null)t=b}return t},
f_(a){var t,s,r,q,p=A.a([],u.d)
u.g.a(a)
t=J.z(a==null?B.f:a)
s=u.f
r=u.N
q=u.X
while(t.k())p.push(s.a(t.gn()).M(0,r,q))
return p},
hA(a1){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b="quantidade",a="entrada_item_id",a0=a1.h(0,"id")
a0=a0==null?"":A.c(a0)
t=a1.h(0,"ambiente_id")
t=t==null?"":A.c(t)
s=a1.h(0,"nome")
s=s==null?"":A.c(s)
r=A.f4(a1.h(0,b),1)<1?1:A.f4(a1.h(0,b),1)
q=a1.h(0,"material")
q=q==null?"":A.c(q)
p=a1.h(0,"pintura")
p=p==null?"":A.c(p)
o=a1.h(0,"cor")
o=o==null?"":A.c(o)
n=a1.h(0,"estado")
n=n==null?"":A.c(n)
m=a1.h(0,"descricao")
m=m==null?"":A.c(m)
l=A.f4(a1.h(0,"ordem"),0)
k=a1.h(0,"subitem")
j=J.X(k)
k=j.v(k,!0)||j.v(k,1)||j.v(k,"1")||j.v(k,"true")
j=a1.h(0,"cantos")
i=J.X(j)
j=i.v(j,!0)||i.v(j,1)||i.v(j,"1")||i.v(j,"true")
if(a1.h(0,"pai_id")==null)i=null
else{i=a1.h(0,"pai_id")
i=i==null?"":A.c(i)}h=a1.h(0,"ficha")
h=h==null?"":A.c(h)
if(a1.h(0,a)==null)g=null
else{g=a1.h(0,a)
g=g==null?"":A.c(g)}f=a1.h(0,"entrada_texto")
f=f==null?"":A.c(f)
e=a1.h(0,"situacao")
e=e==null?"":A.c(e)
d=a1.h(0,"classificacao")
d=d==null?"":A.c(d)
c=a1.h(0,"reparo")
return A.i5(t,j,d,o,m,g,f,n,h,a0,q,s,l,i,p,r,c==null?"":A.c(c),e,k)},
eN(a){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e=A.a([],u.dM)
for(t=a.a,s=a.$ti.i("4?"),r=A.f_(s.a(t.h(0,"ambientes"))),q=r.length,p=0;p<r.length;r.length===q||(0,A.o)(r),++p){o=r[p]
n=o.h(0,"id")
n=n==null?"":A.c(n)
m=o.h(0,"vistoria_id")
if(m!=null)A.c(m)
m=o.h(0,"nome")
m=m==null?"":A.c(m)
l=o.h(0,"complemento")
l=l==null?"":A.c(l)
k=o.h(0,"observacao")
if(k!=null)A.c(k)
k=o.h(0,"ordem")
if(typeof k=="number")k=B.e.S(k)
else{k=A.av(k==null?"":A.c(k),null)
if(k==null)k=0}if(o.h(0,"faxina")==null)j=null
else{j=o.h(0,"faxina")
i=J.X(j)
j=i.v(j,!0)||i.v(j,1)||i.v(j,"1")||i.v(j,"true")}i=o.h(0,"faxina_texto")
e.push(new A.az(n,m,l,k,j,i==null?"":A.c(i)))}B.b.W(e,new A.eO())
r=u.N
h=A.E(r,u.bn)
for(q=A.f_(s.a(t.h(0,"itens"))),n=q.length,m=u.t,p=0;p<q.length;q.length===n||(0,A.o)(q),++p){g=A.hA(q[p])
l=g.b
k=h.h(0,l)
if(k==null){k=A.a([],m)
h.j(0,l,k)
l=k}else l=k
B.b.p(l,g)}for(q=new A.a9(h,h.r,h.e,h.$ti.i("a9<2>"));q.k();)J.hV(q.d,new A.eP())
r=A.E(r,u.dY)
t=u.Y.a(s.a(t.h(0,"marcacoes")))
t=(t==null?B.aa:t).gV()
t=t.gt(t)
s=u.g
q=u.d4
while(t.k()){n=t.gn()
m=A.c(n.a)
l=A.a([],q)
n=s.a(n.b)
n=J.z(n==null?B.f:n)
while(n.k()){f=n.gn()
l.push(f==null?null:A.c(f))}r.j(0,m,l)}return new A.cd(e,h,r)},
kW(c6,c7){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4=null,b5="nome",b6="principal",b7="item",b8="ficha",b9="texto",c0="true",c1="garantia",c2="descricao",c3="reparo",c4="removido",c5="_reparos"
switch(c6){case"init":t=c7.a
s=c7.$ti.i("4?")
r=s.a(t.h(0,"fichas"))
$.cm=A.k7(r==null?"":A.c(r))
r=s.a(t.h(0,"marcas"))
if((r==null?"":A.c(r)).length!==0){r=s.a(t.h(0,"marcas"))
$.dQ=A.kh(r==null?"":A.c(r))}r=s.a(t.h(0,"modelos"))
if((r==null?"":A.c(r)).length!==0){t=s.a(t.h(0,"modelos"))
$.f3=A.ki(t==null?"":A.c(t))}t=$.cm
return A.G(["versao",t.a,"fichas",t.d.a,"modelos",$.f3!=null],u.N,u.K)
case"ambiente":t=$.f3
t.toString
s=c7.a
r=c7.$ti.i("4?")
q=r.a(s.h(0,b5))
p=q==null?"":A.c(q)
if(r.a(s.h(0,b6))==null)o=b4
else{s=r.a(s.h(0,b6))
o=s==null?"":A.c(s)}s=t.aC(p)
r=A.a([],u.J)
for(q=J.z(t.cc(p,B.eJ)),n=u.N,m=u.K;q.k();){l=q.gn()
r.push(A.G(["nome",l.a,"cantos",l.b],n,m))}return A.G(["tipo",s,"itens",r,"subitens",t.bz(p,o),"checklist",t.bf(p,o)],n,m)
case"igual":t=c7.a
s=c7.$ti.i("4?")
r=u.f
q=u.N
n=u.X
m=A.dl(r.a(s.a(t.h(0,"a"))).M(0,q,n))
n=A.dl(r.a(s.a(t.h(0,"b"))).M(0,q,n))
c7=m.gab()
k=n.gab()
return c7.a.toLowerCase()===k.a.toLowerCase()&&c7.c===k.c&&c7.d===k.d&&c7.e===k.e&&c7.f===k.f&&c7.r===k.r&&c7.w===k.w&&c7.y===k.y&&c7.gak()===k.gak()&&c7.z===k.z&&c7.at===k.at&&c7.ax.length===0&&k.ax.length===0&&c7.x===0&&k.x===0
case"situacoes":t=A.a([],u.d)
for(s=A.ml(c7.$ti.i("4?").a(c7.a.h(0,"dados"))),r=s.length,q=u.N,n=u.X,j=0;j<s.length;s.length===r||(0,A.o)(s),++j){i=s[j]
m=i.c
m=m==null?b4:A.lU(m)
l=i.d
l=l==null?b4:l.bt().br()
t.push(A.G(["vistoria_id",i.a,"codigo_rv",i.b,"situacao",m,"liberada_em",l,"liberada_pela_ia",i.e,"refazer_pendentes",i.f],q,n))}return t
case"refazer":t=c7.a
s=c7.$ti.i("4?")
r=s.a(t.h(0,"dados"))
t=s.a(t.h(0,"vistoria"))
h=A.mk(r,t==null?"":A.c(t))
g=A.eN(c7)
t=A.a([],u.d)
for(s=h.length,r=u.N,q=u.X,j=0;j<h.length;h.length===s||(0,A.o)(h),++j){f=h[j]
n=f.w
n=n==null?b4:n.bt().br()
m=f.x.b
n=A.G(["id",f.a,"vistoria_id",f.b,"ambiente_id",f.c,"ambiente",f.d,"item_id",f.e,"item",f.f,"motivo",f.r,"em",n,"estado",m],r,q)
l=A.cK(r,q)
l.G(0,n)
l.j(0,"estado",m)
t.push(l)}return A.G(["pedidos",t,"liberados",A.mj(h,g.b),"emAberto",A.ms(h)],r,u.K)
case"trocas":t=A.a([],u.L)
s=u.g.a(c7.$ti.i("4?").a(c7.a.h(0,"pares")))
s=J.z(s==null?B.f:s)
r=u.j
while(s.k()){f=s.gn()
if(r.b(f)&&J.a0(f)>=2){q=J.Q(f)
t.push(new A.d(A.c(q.h(f,0)),A.c(q.h(f,1))))}}A.kt(t)
return A.G(["quantas",$.ht.length],u.N,u.S)
case"ficha":return A.l2(c7)
case"marcas":e=$.dQ
t=c7.a
s=c7.$ti.i("4?")
r=s.a(t.h(0,"fichaId"))
r=r==null?"":A.c(r)
q=s.a(t.h(0,b7))
d=A.iZ(r,q==null?"":A.c(q))
if(e==null||d==null)return A.a([],u.s)
r=s.a(t.h(0,b9))
r=r==null?"":A.c(r)
t=s.a(t.h(0,"fichaId"))
t=B.eI.h(0,t==null?"":A.c(t))
return e.b1(d,r,t==null?B.c:t,8)
case"peca":t=c7.a
s=c7.$ti.i("4?")
r=s.a(t.h(0,b5))
p=r==null?"":A.c(r)
r=s.a(t.h(0,b8))
r=r==null?"":A.c(r)
q=s.a(t.h(0,b7))
f=A.fW(p,r,q==null?"":A.c(q))
r=s.a(t.h(0,b8))
r=r==null?"":A.c(r)
q=s.a(t.h(0,b7))
q=q==null?"":A.c(q)
if(A.fT(p)!=null)r=A.lt(p)
else{r=A.fW(p,r,q).c
if(r==null)r=B.cz}q=$.dQ
if(q==null||f.d.length===0)t=A.a([],u.s)
else{n=s.a(t.h(0,b9))
n=n==null?"":A.c(n)
t=s.a(t.h(0,"todas"))
s=J.X(t)
t=s.v(t,!0)||s.v(t,1)||s.v(t,"1")||s.v(t,c0)?400:8
t=q.bA(f.d,n,t)}c=A.fT(p)
if(c==null)s=B.q
else{s=A.a([c],u.s)
B.b.G(s,B.q)}return A.G(["rotuloTipo",f.a,"tipos",f.b,"materiais",r,"marcas",t,"completo",f.e,"funciona",f.f,"rotuloVariante",f.r,"variantes",f.w,"conservacoes",s,"completudes",B.dj,"funcionamentos",A.mc(p),"problemas",A.mw(p),"iluminacao",A.fA(p),"estruturaFixa",A.fT(p)!=null,"lampadas",B.cs,"semLampada","sem l\xe2mpada"],u.N,u.K)
case"componentes":t=c7.a
s=c7.$ti.i("4?")
r=s.a(t.h(0,b8))
b=A.cn(A.aS(r==null?"":A.c(r)))
r=A.a([],u.m)
for(q=A.f_(s.a(t.h(0,"lista"))),n=q.length,j=0;j<q.length;q.length===n||(0,A.o)(q),++j)r.push(A.dl(q[j]))
q=s.a(t.h(0,b8))
a=A.lW(A.aS(q==null?"":A.c(q)),r)
q=A.dc(a)
n=A.d9(r)
t=s.a(t.h(0,b9))
t=A.mH(t==null?"":A.c(t),b,r)
s=A.a([],u.d)
for(r=A.cn(a),m=r.length,j=0;j<r.length;r.length===m||(0,A.o)(r),++j)s.push(r[j].aA())
return A.G(["ficha",q,"frase",n,"texto",t,"lista",s],u.N,u.X)
case"corrigir":t=c7.$ti.i("4?").a(c7.a.h(0,b9))
c7=A.ks(t==null?"":A.c(t))
a=B.E.aP(c7.b)
t=u.N
s=A.a3(c7.a,t)
B.b.G(s,a.b)
return A.G(["texto",a.a,"alteracoes",s,"avisos",a.c],t,u.K)
case"nome":t=c7.$ti.i("4?").a(c7.a.h(0,b5))
return A.mp(t==null?"":A.c(t))
case"coerencia":t=c7.a
s=c7.$ti.i("4?")
r=A.hA(u.f.a(s.a(t.h(0,b7))).M(0,u.N,u.X))
q=$.cm
q.toString
t=s.a(t.h(0,c1))
return A.hG(r,q,t==null?"":A.c(t))
case"pendencias":g=A.eN(c7)
t=c7.a
s=c7.$ti.i("4?")
r=s.a(t.h(0,"saida"))
q=J.X(r)
a0=q.v(r,!0)||q.v(r,1)||q.v(r,"1")||q.v(r,c0)
r=g.a
q=g.b
n=g.c
if(a0)a1=A.mu(r,q,n)
else{m=$.cm
t=s.a(t.h(0,c1))
a1=A.mt(r,q,n,m,t==null?"":A.c(t))}t=A.a([],u.d)
for(s=a1.length,r=u.N,q=u.X,j=0;j<a1.length;a1.length===s||(0,A.o)(a1),++j){f=a1[j]
n=f.b
n=n==null?b4:n.a
m=f.c
l=f.gc5()
a2=m!==B.R&&m!==B.S&&m!==B.G
t.push(A.G(["ambiente_id",f.a.a,"item_id",n,"falta",m.b,"detalhe",f.d,"descricao",l,"importante",a2],r,q))}return t
case"reparos":g=A.eN(c7)
t=$.cm
s=c7.$ti.i("4?").a(c7.a.h(0,"incluirRemovidos"))
r=J.X(s)
s=r.v(s,!0)||r.v(s,1)||r.v(s,"1")||r.v(s,c0)
a1=A.mG(g.a,g.b,g.c,t,s)
s=A.a([],u.J)
for(t=a1.length,r=u.N,q=u.K,j=0;j<a1.length;a1.length===t||(0,A.o)(a1),++j){a=a1[j]
n=a.b
m=n.d
l=n.c
m=m.length===0?l:l+" \u2013 "+m
l=a.c
a2=a.e
a3=a.w
s.push(A.G(["numero",a.a,"ambiente_id",n.a,"ambiente",m,"item_id",l.a,"item",l.c,"defeito",a.d,"reparo",a2,"origem",a.f,"chave",a.r,"reparoSugerido",a3,"removido",a.x,"editado",a2!==a3],r,q))}return s
case"numeracao":g=A.eN(c7)
return A.j8(g.a,g.b)
case"ajustarReparo":t=c7.a
s=c7.$ti.i("4?")
r=s.a(t.h(0,b8))
r=A.aS(r==null?"":A.c(r))
q=s.a(t.h(0,"chave"))
q=q==null?"":A.c(q)
if(s.a(t.h(0,c3))==null)n=b4
else{n=s.a(t.h(0,c3))
n=n==null?"":A.c(n)}if(s.a(t.h(0,c4))==null)t=b4
else{t=s.a(t.h(0,c4))
s=J.X(t)
t=s.v(t,!0)||s.v(t,1)||s.v(t,"1")||s.v(t,c0)}s=u.f
m=u.N
l=u.X
a4=s.b(r.h(0,c5))?A.hn(s.a(r.h(0,c5)),m,l):A.E(m,l)
a5=s.b(a4.h(0,q))?A.hn(s.a(a4.h(0,q)),m,l):A.E(m,l)
if(n!=null)a5.j(0,c3,n)
if(t!=null)a5.j(0,c4,t)
a4.j(0,q,a5)
t=A.by(r,m,l)
t.j(0,c5,a4)
return A.dc(t)
case"reparoManual":t=c7.a
s=c7.$ti.i("4?")
r=s.a(t.h(0,b8))
r=A.aS(r==null?"":A.c(r))
q=s.a(t.h(0,"indice"))==null?b4:A.f4(s.a(t.h(0,"indice")),0)
if(s.a(t.h(0,c2))==null)n=b4
else{n=s.a(t.h(0,c2))
n=n==null?"":A.c(n)}if(s.a(t.h(0,c3))==null)t=b4
else{t=s.a(t.h(0,c3))
t=t==null?"":A.c(t)}return A.dc(A.mA(r,n,q,t))
case"classificar":t=c7.a
s=c7.$ti.i("4?")
r=s.a(t.h(0,b9))
a6=r==null?"":A.c(r)
t=s.a(t.h(0,b7))
a7=t==null?"":A.c(t)
t=A.lT(a6,a7)
s=A.hP(a6,a7)
r=A.mv(a6,a7)
q=A.mz(a6)
n=B.a.l(a6).length===0?"":A.aZ(a6,a7)
m=A.a([],u.u)
for(l=u.N,j=0;j<5;++j){a8=B.cm[j]
m.push(A.G(["id",a8.b,"rotulo",a8.c,"artigo",a8.d],l,l))}return A.G(["classificacao",t,"estrutura",s,"avaliarFissura",r,"reparoLocador",q,"reparo",n,"classificacoes",m],l,u.X)
case"pecasSaida":t=c7.a
s=c7.$ti.i("4?")
r=s.a(t.h(0,"fichaEntrada"))
a9=A.cn(A.aS(r==null?"":A.c(r)))
b0=A.f_(s.a(t.h(0,"pecas")))
r=A.a([],u.dc)
for(b1=0;q=a9.length,b1<q;++b1){if(b1<b0.length){if(!(b1<q))return A.i(a9,b1)
q=a9[b1]
n=b0[b1]
n=n.$ti.i("4?").a(n.a.h(0,"presentes"))
if(!(b1<a9.length))return A.i(a9,b1)
m=a9[b1].b
if(typeof n=="number")n=B.e.S(n)
else{n=A.av(n==null?"":A.c(n),b4)
if(n==null)n=m}if(!(b1<b0.length))return A.i(b0,b1)
m=b0[b1]
m=m.$ti.i("4?").a(m.a.h(0,"queimadas"))
if(typeof m=="number")m=B.e.S(m)
else{m=A.av(m==null?"":A.c(m),b4)
if(m==null)m=0}if(!(b1<b0.length))return A.i(b0,b1)
l=b0[b1]
l=l.$ti.i("4?").a(l.a.h(0,"estado"))
l=l==null?"":A.c(l)
if(!(b1<b0.length))return A.i(b0,b1)
a2=b0[b1]
a2=a2.$ti.i("4?").a(a2.a.h(0,"marca"))
q=new A.bY(q,n,m,l,a2==null?"":A.c(a2))}else{q=a9[b1]
n=q.d
if(B.b.m(B.h,n))n=""
if(!(b1<a9.length))return A.i(a9,b1)
n=new A.bY(q,q.b,q.x,n,a9[b1].z)
q=n}r.push(q)}q=A.a([],u.d)
for(n=a9.length,j=0;j<a9.length;a9.length===n||(0,A.o)(a9),++j)q.push(a9[j].aA())
t=s.a(t.h(0,b7))
return A.G(["entrada",q,"apontamentos",A.lQ(r,t==null?"":A.c(t))],u.N,u.ew)
case"copiar":t=c7.a
s=c7.$ti.i("4?")
r=s.a(t.h(0,"origem"))
b2=A.j5(A.aS(r==null?"":A.c(r)))
t=s.a(t.h(0,b8))
return A.dc(A.lP(A.aS(t==null?"":A.c(t)),b2))
case"fotosMinimas":t=c7.$ti.i("4?").a(c7.a.h(0,b5))
return A.ma(t==null?"":A.c(t))
case"garantia":t=c7.a
s=c7.$ti.i("4?")
r=s.a(t.h(0,c1))
b3=r==null?"":A.c(r)
r=B.r.T(B.a.l(b3).toLowerCase())
q=A.hL(b3)
t=s.a(t.h(0,b9))
return A.G(["pedePinturaNova",r,"nome",q,"proibida",A.ja(t==null?"":A.c(t),b3)],u.N,u.X)}throw A.j(A.di("opera\xe7\xe3o desconhecida: "+c6))},
l2(e0){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,c0,c1,c2,c3,c4,c5,c6,c7,c8,c9,d0,d1,d2,d3,d4,d5="true",d6="garantia",d7="itemJson",d8={},d9=$.cm
d9.toString
t=e0.a
s=e0.$ti.i("4?")
r=s.a(t.h(0,"item"))
q=r==null?"":A.c(r)
r=s.a(t.h(0,"ambiente"))
p=r==null?"":A.c(r)
r=s.a(t.h(0,"saida"))
o=J.X(r)
n=o.v(r,!0)||o.v(r,1)||o.v(r,"1")||o.v(r,d5)
m=d9.aR(q)
r=s.a(t.h(0,"ficha"))
l=d8.a=A.aS(r==null?"":A.c(r))
r=u.f
if(r.b(s.a(t.h(0,"definir")))){o=u.N
k=u.X
j=r.a(s.a(t.h(0,"definir"))).M(0,o,k)
i=j.a
h=j.$ti.i("4?")
g=h.a(i.h(0,"id"))
f=g==null?"":A.c(g)
e=h.a(i.h(0,"valor"))
o=A.by(l,o,k)
d=!0
if(e!=null)if(!(typeof e=="string"&&e.length===0)){if(!(u.j.b(e)&&J.ai(e)))k=r.b(e)&&e.gB(e)
else k=d
d=k}if(d)o.U(0,f)
else o.j(0,f,e)
l=A.mm(o,f)
d8.a=l
o=l}else o=l
k=s.a(t.h(0,"carregar"))
i=J.X(k)
if((i.v(k,!0)||i.v(k,1)||i.v(k,"1")||i.v(k,d5))&&!n){l=d8.a=A.lX(m,q,o)
if(l.gB(l)){o=s.a(t.h(0,d6))
o=B.r.T(B.a.l(o==null?"":A.c(o)).toLowerCase())&&B.ah.m(0,m.a)}else o=!1
if(o){l=A.G(["pintura","nova"],u.N,u.X)
d8.a=l
o=l}else o=l}o=o.h(0,"aparelho")
c=A.c(o==null?"":o)
b=new A.eR(d8,m,q,c,p)
a=new A.eS(d8,b)
a0=new A.eQ(m)
o=u.d
a1=A.a([],o)
for(k=m.x,i=k.length,h=u.N,g=u.X,a2=u.G,a3=m.a,a4=u.dW,a5=d9.b,a6=A.n(a5).i("b4<1,2>"),a7=u.K,a8=u.J,a9=u.s,b0=0;b1=k.length,b0<b1;k.length===i||(0,A.o)(k),++b0){b2=k[b0]
b1=a2.a(d8.a)
if(m.ai(b2,b1))b1=!b2.ok||A.a4(b1.h(0,b2.a))
else b1=!1
if(b1){if(b2.c===B.w)b1=B.M.m(0,b2.a)||B.N.m(0,a3)
else b1=!1
if(b1){e=d8.a.h(0,b2.a)
b1=r.b(e)&&e.gL(e)}else b1=!0
b1=b1&&m.bX(b2,q,c)&&!a.$1(b2)}else b1=!1
if(!b1)continue
b1=b2.a
b3=b2.c
b4=A.G(["id",b1,"rotulo",b2.b,"ajuda",b2.k2,"tipo",b3.b,"outro",b2.e,"semTeste",b2.db,"defeito",b2.id,"unidade",b2.dx,"valor",d8.a.h(0,b1)],h,g)
if(b3===B.m||b3===B.D){b1=A.a([],o)
for(b3=b.$1(b2),b5=b3.length,b6=0;b6<b3.length;b3.length===b5||(0,A.o)(b3),++b6){b7=b3[b6]
b1.push(A.G(["valor",b7.a,"negativo",b7.e,"dica",b7.f],h,g))}b4.j(0,"opcoes",b1)
b1=A.a([],a9)
for(b3=b2.d,b5=b3.length,b6=0;b6<b3.length;b3.length===b5||(0,A.o)(b3),++b6)b1.push(b3[b6].a)
b4.j(0,"conhecidas",b1)}else if(b3===B.w){b1=A.a([],a8)
for(b3=b2.d,b5=b3.length,b6=0;b6<b3.length;b3.length===b5||(0,A.o)(b3),++b6){b7=b3[b6]
b1.push(A.G(["valor",b7.a,"negativo",b7.e],h,a7))}b4.j(0,"opcoes",b1)}else if(b3===B.O){b8=m.bn(b2,d8.a)
if(b8==null)b8="tinta"
b1=b8==="tinta"
b4.j(0,"comMarcas",b1)
if(b1){b1=A.E(h,a4)
for(b3=new A.b4(a5,a5.r,a5.e,a6);b3.k();){b9=b3.d
b1.j(0,b9.a,a0.$1(b9.b))}}else{if(J.ai(m.bi(b8))){b1=a5.h(0,"Gen\xe9ricas")
if(b1==null)b1=B.a2}else b1=m.bi(b8)
b1=A.G(["",a0.$1(b1)],h,a4)}b4.j(0,"paletas",b1)}else if(b1==="marca")b4.j(0,"marcas",$.dQ!=null&&A.iZ(a3,q)!=null)
B.b.p(a1,b4)}c0=a3!=="generica"&&b1!==0
c1=r.b(s.a(t.h(0,d7)))?A.hA(r.a(s.a(t.h(0,d7))).M(0,h,g)):null
if(!c0)if(c1==null)c2=""
else{r=c1.c2("")
k=r.c
c3=A.a5(k)
i=r.d
c4=i>1
c5=A.a([],a9)
c6=B.a.l(r.e)
if(c4){c7=k.toLowerCase()
a2=!(B.b.A(B.eh,B.a.gaF(c7))||B.a.m(c7," e "))}else a2=!1
if(a2){c8=A.cr(k.toLowerCase())
k=A.ax(i,c3)
i=c6.length===0?"":" "+c6
c6=k+" "+c8+i}if(c6.length!==0)B.b.p(c5,c6)
k=r.f
if(k.length!==0)B.b.p(c5,"com pintura "+k)
i=r.r
if(i.length!==0)B.b.p(c5,"na cor "+i)
c9=B.b.I(c5," ")
r=r.w
if(r.length!==0&&r!==k){d0=A.kZ(r,c3,c4)
c9=c9.length===0?d0:c9+", "+d0}c2=B.E.aP(c9).a}else{d1=A.kY(m,a2.a(d8.a),d9.f)
c2=d1.length===0?"":B.E.aP(d1).a}d2=A.cn(d8.a)
r=$.f3
if(r==null||p.length===0)d3=B.c
else{k=s.a(t.h(0,"subitem"))
i=J.X(k)
d3=r.bf(p,i.v(k,!0)||i.v(k,1)||i.v(k,"1")||i.v(k,d5)?null:q)}if(J.ai(d3))d3=A.jd(m,m,q)
if(J.ai(d3))d3=A.jd(m,d9.gaE(),q)
d4=A.dc(d8.a)
r=d8.a
k=n?"":A.j7(c2,d2)
o=A.a([],o)
for(i=d2.length,b0=0;b0<d2.length;d2.length===i||(0,A.o)(d2),++b0)o.push(d2[b0].aA())
i=A.d9(d2)
a2=A.a3(A.j2(d8.a,m),h)
B.b.G(a2,A.j3(d2))
if(c1==null)d9=A.a([],a9)
else{a4=c1.c3(d4)
t=s.a(t.h(0,d6))
d9=A.hG(a4,d9,t==null?"":A.c(t))}return A.G(["fichaId",a3,"fichaNome",m.b,"usaFicha",c0,"ficha",d4,"respostas",r,"campos",a1,"frase",k,"componentes",o,"fraseComponentes",i,"sugestoesComponentes",d3,"defeitos",a2,"coerencia",d9],h,g)},
fS:function fS(){},
eO:function eO(){},
eP:function eP(){},
eR:function eR(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
eS:function eS(a,b){this.a=a
this.b=b},
eQ:function eQ(a){this.a=a},
jg(a){return v.mangledGlobalNames[a]},
mM(a){throw A.V(A.ib(a),new Error())},
mN(){throw A.V(A.ib(""),new Error())},
kV(a,b,c,d){u.Z.a(a)
A.aw(d)
if(d>=2)return a.$2(b,c)
if(d===1)return a.$1(b)
return a.$0()},
mB(a){var t,s,r,q,p,o,n,m="aaaaaeeeeiiiiooooouuuucn"
for(t=a.toLowerCase().split(""),s=t.length,r=0,q="";r<s;++r,q=n){p=t[r]
o=B.a.a_("\xe1\xe0\xe2\xe3\xe4\xe9\xe8\xea\xeb\xed\xec\xee\xef\xf3\xf2\xf4\xf5\xf6\xfa\xf9\xfb\xfc\xe7\xf1",p)
if(o<0)n=p
else{if(!(o<24))return A.i(m,o)
n=m[o]}n=q+n}return q.charCodeAt(0)==0?q:q},
j5(a){var t,s,r,q,p,o,n,m=A.E(u.N,u.X)
for(t=a.gV(),t=t.gt(t),s=u.j,r=u.f;t.k();){q=t.gn()
p=q.a
o=!1
if(!(B.ai.m(0,p)||B.a.C(p,"_"))){n=q.b
if(n!=null)if(!(typeof n=="string"&&B.a.l(n).length===0))if(!(s.b(n)&&J.ai(n)))o=!(r.b(n)&&n.gB(n))}if(o)m.j(0,p,q.b)}return m},
lP(a,b){var t,s,r,q=A.E(u.N,u.X)
for(t=a.gV(),t=t.gt(t);t.k();){s=t.gn()
r=s.a
if(B.ai.m(0,r)||B.a.C(r,"_"))q.j(0,r,s.b)}q.G(0,A.j5(b))
return q},
mp(a){var t,s,r,q,p,o,n,m,l,k,j=B.a.l(a),i=A.f("\\s+",!0,!1),h=A.F(j,i," ")
j=A.f("[^A-Za-z\xc0-\xd6\xd8-\xf6\xf8-\xff]",!0,!1)
t=A.F(h,j,"")
if(t.length<2||t!==t.toUpperCase()||t===t.toLowerCase())return h
s=h.split(" ")
r=A.a([],u.s)
for(q=0;j=s.length,q<j;++q){p=s[q]
i=A.f("[^A-Za-z\xc0-\xd6\xd8-\xf6\xf8-\xff0-9]",!0,!1)
o=A.F(p,i,"")
n=B.jx.m(0,o.toUpperCase())
i=A.f("\\d",!0,!1)
m=i.b.test(p)
l=o.length===1&&q===j-1&&q>0
B.b.p(r,n||m||l?p:p.toLowerCase())}k=B.b.I(r," ")
j=k.length
if(j===0)return k
if(0>=j)return A.i(k,0)
return k[0].toUpperCase()+B.a.K(k,1)}},B={}
var w=[A,J,B]
var $={}
A.hl.prototype={}
J.cD.prototype={
v(a,b){return a===b},
gN(a){return A.cO(a)},
u(a){return"Instance of '"+A.cP(a)+"'"},
gac(a){return A.bo(A.hz(this))}}
J.cF.prototype={
u(a){return String(a)},
gN(a){return a?519018:218159},
gac(a){return A.bo(u.y)},
$iaM:1,
$ir:1}
J.bS.prototype={
v(a,b){return null==b},
u(a){return"null"},
gN(a){return 0},
$iaM:1}
J.bx.prototype={$ibw:1}
J.aV.prototype={
gN(a){return 0},
u(a){return String(a)}}
J.e7.prototype={}
J.aO.prototype={}
J.bT.prototype={
u(a){var t=a[$.ji()]
if(t==null)t=a[$.hQ()]
if(t==null)return this.bB(a)
return"JavaScript function for "+J.aT(t)},
$ib2:1}
J.p.prototype={
au(a,b){return new A.aB(a,A.B(a).i("@<1>").E(b).i("aB<1,2>"))},
p(a,b){A.B(a).c.a(b)
a.$flags&1&&A.bK(a,29)
a.push(b)},
bp(a,b){a.$flags&1&&A.bK(a,"removeAt",1)
if(b<0||b>=a.length)throw A.j(A.e8(b,null))
return a.splice(b,1)[0]},
G(a,b){var t
A.B(a).i("h<1>").a(b)
a.$flags&1&&A.bK(a,"addAll",2)
if(Array.isArray(b)){this.bE(a,b)
return}for(t=J.z(b);t.k();)a.push(t.gn())},
bE(a,b){var t,s
u.n.a(b)
t=b.length
if(t===0)return
if(a===b)throw A.j(A.N(a))
for(s=0;s<t;++s)a.push(b[s])},
bZ(a){a.$flags&1&&A.bK(a,"clear","clear")
a.length=0},
ah(a,b,c){var t=A.B(a)
return new A.L(a,t.E(c).i("1(2)").a(b),t.i("@<1>").E(c).i("L<1,2>"))},
I(a,b){var t,s=A.ho(a.length,"",!1,u.N)
for(t=0;t<a.length;++t)this.j(s,t,A.c(a[t]))
return s.join(b)},
an(a,b,c,d){var t,s,r
d.a(b)
A.B(a).E(d).i("1(1,2)").a(c)
t=a.length
for(s=b,r=0;r<t;++r){s=c.$2(s,a[r])
if(a.length!==t)throw A.j(A.N(a))}return s},
bk(a,b,c){var t,s,r,q=A.B(a)
q.i("r(1)").a(b)
q.i("1()?").a(c)
t=a.length
for(s=0;s<t;++s){r=a[s]
if(b.$1(r))return r
if(a.length!==t)throw A.j(A.N(a))}if(c!=null)return c.$0()
throw A.j(A.aj())},
P(a,b){if(!(b>=0&&b<a.length))return A.i(a,b)
return a[b]},
aG(a,b,c){var t=a.length
if(b>t)throw A.j(A.T(b,0,t,"start",null))
if(c==null)c=t
else if(c<b||c>t)throw A.j(A.T(c,b,t,"end",null))
if(b===c)return A.a([],A.B(a))
return A.a(a.slice(b,c),A.B(a))},
gF(a){if(a.length>0)return a[0]
throw A.j(A.aj())},
gaX(a){var t=a.length
if(t>0)return a[t-1]
throw A.j(A.aj())},
gby(a){var t=a.length
if(t===1){if(0>=t)return A.i(a,0)
return a[0]}if(t===0)throw A.j(A.aj())
throw A.j(A.k8())},
A(a,b){var t,s
A.B(a).i("r(1)").a(b)
t=a.length
for(s=0;s<t;++s){if(b.$1(a[s]))return!0
if(a.length!==t)throw A.j(A.N(a))}return!1},
a5(a,b){var t,s
A.B(a).i("r(1)").a(b)
t=a.length
for(s=0;s<t;++s){if(!b.$1(a[s]))return!1
if(a.length!==t)throw A.j(A.N(a))}return!0},
W(a,b){var t,s,r,q,p,o=A.B(a)
o.i("l(1,1)?").a(b)
a.$flags&2&&A.bK(a,"sort")
t=a.length
if(t<2)return
if(b==null)b=J.ld()
if(t===2){s=a[0]
r=a[1]
o=b.$2(s,r)
if(typeof o!=="number")return o.Y()
if(o>0){a[0]=r
a[1]=s}return}q=0
if(o.c.b(null))for(p=0;p<a.length;++p)if(a[p]===void 0){a[p]=null;++q}a.sort(A.m_(b,2))
if(q>0)this.bP(a,q)},
bP(a,b){var t,s=a.length
for(;t=s-1,s>0;s=t)if(a[t]===null){a[t]=void 0;--b
if(b===0)break}},
a_(a,b){var t,s=a.length
if(0>=s)return-1
for(t=0;t<s;++t){if(!(t<a.length))return A.i(a,t)
if(J.P(a[t],b))return t}return-1},
m(a,b){var t
for(t=0;t<a.length;++t)if(J.P(a[t],b))return!0
return!1},
gB(a){return a.length===0},
gL(a){return a.length!==0},
u(a){return A.hj(a,"[","]")},
gt(a){return new J.b_(a,a.length,A.B(a).i("b_<1>"))},
gN(a){return A.cO(a)},
gq(a){return a.length},
sq(a,b){a.$flags&1&&A.bK(a,"set length","change the length of")
if(b<0)throw A.j(A.T(b,0,null,"newLength",null))
if(b>a.length)A.B(a).c.a(null)
a.length=b},
h(a,b){if(!(b>=0&&b<a.length))throw A.j(A.hI(a,b))
return a[b]},
j(a,b,c){A.B(a).c.a(c)
a.$flags&2&&A.bK(a)
if(!(b>=0&&b<a.length))throw A.j(A.hI(a,b))
a[b]=c},
aZ(a,b){return new A.am(a,b.i("am<0>"))},
aT(a,b){var t
A.B(a).i("r(1)").a(b)
if(0>=a.length)return-1
for(t=0;t<a.length;++t)if(b.$1(a[t]))return t
return-1},
$ix:1,
$ih:1,
$ik:1}
J.cE.prototype={
cj(a){var t,s,r
if(!Array.isArray(a))return null
t=a.$flags|0
if((t&4)!==0)s="const, "
else if((t&2)!==0)s="unmodifiable, "
else s=(t&1)!==0?"fixed, ":""
r="Instance of '"+A.cP(a)+"'"
if(s==="")return r
return r+" ("+s+"length: "+a.length+")"}}
J.dF.prototype={}
J.b_.prototype={
gn(){var t=this.d
return t==null?this.$ti.c.a(t):t},
k(){var t,s=this,r=s.a,q=r.length
if(s.b!==q){r=A.o(r)
throw A.j(r)}t=s.c
if(t>=q){s.d=null
return!1}s.d=r[t]
s.c=t+1
return!0},
$iy:1}
J.bv.prototype={
O(a,b){var t
A.hx(b)
if(a<b)return-1
else if(a>b)return 1
else if(a===b){if(a===0){t=this.gaW(b)
if(this.gaW(a)===t)return 0
if(this.gaW(a))return-1
return 1}return 0}else if(isNaN(a)){if(isNaN(b))return 0
return 1}else return-1},
gaW(a){return a===0?1/a<0:a<0},
S(a){var t
if(a>=-2147483648&&a<=2147483647)return a|0
if(isFinite(a)){t=a<0?Math.ceil(a):Math.floor(a)
return t+0}throw A.j(A.cZ(""+a+".toInt()"))},
aY(a){if(a>0){if(a!==1/0)return Math.round(a)}else if(a>-1/0)return 0-Math.round(0-a)
throw A.j(A.cZ(""+a+".round()"))},
bq(a){if(a<0)return-Math.round(-a)
else return Math.round(a)},
av(a,b,c){if(B.d.O(b,c)>0)throw A.j(A.lR(b))
if(this.O(a,b)<0)return b
if(this.O(a,c)>0)return c
return a},
u(a){if(a===0&&1/a<0)return"-0.0"
else return""+a},
gN(a){var t,s,r,q,p=a|0
if(a===p)return p&536870911
t=Math.abs(a)
s=Math.log(t)/0.6931471805599453|0
r=Math.pow(2,s)
q=t<1?t/r:r/t
return((q*9007199254740992|0)+(q*3542243181176521|0))*599197+s*1259&536870911},
bx(a,b){var t=a%b
if(t===0)return 0
if(t>0)return t
return t+b},
aq(a,b){return(a|0)===a?a/b|0:this.bT(a,b)},
bT(a,b){var t=a/b
if(t>=-2147483648&&t<=2147483647)return t|0
if(t>0){if(t!==1/0)return Math.floor(t)}else if(t>-1/0)return Math.ceil(t)
throw A.j(A.cZ("Result of truncating division is "+A.c(t)+": "+A.c(a)+" ~/ "+b))},
bc(a,b){var t
if(a>0)t=this.bR(a,b)
else{t=b>31?31:b
t=a>>t>>>0}return t},
bR(a,b){return b>31?0:a>>>b},
gac(a){return A.bo(u.H)},
$iaq:1,
$iah:1}
J.bR.prototype={
gac(a){return A.bo(u.S)},
$iaM:1,
$il:1}
J.cG.prototype={
gac(a){return A.bo(u.i)},
$iaM:1}
J.aH.prototype={
ar(a,b,c){var t=b.length
if(c>t)throw A.j(A.T(c,0,t,null,null))
return new A.d7(b,a,c)},
Z(a,b){return this.ar(a,b,0)},
az(a,b,c){var t,s,r,q,p=null
if(c<0||c>b.length)throw A.j(A.T(c,0,b.length,p,p))
t=a.length
s=b.length
if(c+t>s)return p
for(r=0;r<t;++r){q=c+r
if(!(q>=0&&q<s))return A.i(b,q)
if(b.charCodeAt(q)!==a.charCodeAt(r))return p}return new A.bC(c,a)},
H(a,b){var t=b.length,s=a.length
if(t>s)return!1
return b===this.K(a,s-t)},
aB(a,b,c){return A.jc(a,b,c,0)},
a3(a,b){var t
if(typeof b=="string")return A.a(a.split(b),u.s)
else{if(b instanceof A.aI){t=b.e
t=!(t==null?b.e=b.bG():t)}else t=!1
if(t)return A.a(a.split(b.b),u.s)
else return this.bI(a,b)}},
bI(a,b){var t,s,r,q,p,o,n=A.a([],u.s)
for(t=J.hg(b,a),t=t.gt(t),s=0,r=1;t.k();){q=t.gn()
p=q.ga4()
o=q.ga8()
r=o-p
if(r===0&&s===p)continue
B.b.p(n,this.D(a,s,p))
s=o}if(s<a.length||r>0)B.b.p(n,this.K(a,s))
return n},
b0(a,b,c){var t,s
u.E.a(b)
t=a.length
if(c>t)throw A.j(A.T(c,0,t,null,null))
if(typeof b=="string"){s=c+b.length
if(s>t)return!1
return b===a.substring(c,s)}return J.jQ(b,a,c)!=null},
C(a,b){return this.b0(a,b,0)},
D(a,b,c){return a.substring(b,A.ir(b,c,a.length))},
K(a,b){return this.D(a,b,null)},
l(a){var t,s,r,q=a.trim(),p=q.length
if(p===0)return q
if(0>=p)return A.i(q,0)
if(q.charCodeAt(0)===133){t=J.kd(q,1)
if(t===p)return""}else t=0
s=p-1
if(!(s>=0))return A.i(q,s)
r=q.charCodeAt(s)===133?J.i9(q,s):p
if(t===0&&r===p)return q
return q.substring(t,r)},
bu(a){var t,s=a.trimEnd(),r=s.length
if(r===0)return s
t=r-1
if(!(t>=0))return A.i(s,t)
if(s.charCodeAt(t)!==133)return s
return s.substring(0,J.i9(s,t))},
aS(a,b,c){var t,s,r,q
if(c<0||c>a.length)throw A.j(A.T(c,0,a.length,null,null))
if(typeof b=="string")return a.indexOf(b,c)
if(b instanceof A.aI){t=b.aL(a,c)
return t==null?-1:t.b.index}for(s=a.length,r=J.da(b),q=c;q<=s;++q)if(r.az(b,a,q)!=null)return q
return-1},
a_(a,b){return this.aS(a,b,0)},
bl(a,b,c){var t,s,r
if(c==null)c=a.length
else if(c<0||c>a.length)throw A.j(A.T(c,0,a.length,null,null))
if(typeof b=="string"){t=b.length
s=a.length
if(c+t>s)c=s-t
return a.lastIndexOf(b,c)}for(t=J.da(b),r=c;r>=0;--r)if(t.az(b,a,r)!=null)return r
return-1},
bg(a,b,c){var t
u.E.a(b)
t=a.length
if(c>t)throw A.j(A.T(c,0,t,null,null))
return A.h5(a,b,c)},
m(a,b){return this.bg(a,b,0)},
O(a,b){var t
A.q(b)
if(a===b)t=0
else t=a<b?-1:1
return t},
u(a){return a},
gN(a){var t,s,r
for(t=a.length,s=0,r=0;r<t;++r){s=s+a.charCodeAt(r)&536870911
s=s+((s&524287)<<10)&536870911
s^=s>>6}s=s+((s&67108863)<<3)&536870911
s^=s>>11
return s+((s&16383)<<15)&536870911},
gac(a){return A.bo(u.N)},
gq(a){return a.length},
$iaM:1,
$iaq:1,
$ib9:1,
$ib:1}
A.aX.prototype={
gt(a){return new A.bL(J.z(this.ga7()),A.n(this).i("bL<1,2>"))},
gq(a){return J.a0(this.ga7())},
gB(a){return J.ai(this.ga7())},
gL(a){return J.dh(this.ga7())},
gF(a){return A.n(this).y[1].a(J.dg(this.ga7()))},
u(a){return J.aT(this.ga7())}}
A.bL.prototype={
k(){return this.a.k()},
gn(){return this.$ti.y[1].a(this.a.gn())},
$iy:1}
A.b0.prototype={
ga7(){return this.a}}
A.c8.prototype={$ix:1}
A.c7.prototype={
h(a,b){return this.$ti.y[1].a(J.hT(this.a,b))},
j(a,b,c){var t=this.$ti
J.jM(this.a,b,t.c.a(t.y[1].a(c)))},
sq(a,b){J.jR(this.a,b)},
p(a,b){var t=this.$ti
J.hf(this.a,t.c.a(t.y[1].a(b)))},
W(a,b){var t
this.$ti.i("l(2,2)?").a(b)
t=b==null?null:new A.eq(this,b)
J.hV(this.a,t)},
$ix:1,
$ik:1}
A.eq.prototype={
$2(a,b){var t=this.a.$ti,s=t.c
s.a(a)
s.a(b)
t=t.y[1]
return this.b.$2(t.a(a),t.a(b))},
$S(){return this.a.$ti.i("l(1,1)")}}
A.aB.prototype={
au(a,b){return new A.aB(this.a,this.$ti.i("@<1>").E(b).i("aB<1,2>"))},
ga7(){return this.a}}
A.b1.prototype={
M(a,b,c){return new A.b1(this.a,this.$ti.i("@<1,2>").E(b).E(c).i("b1<1,2,3,4>"))},
h(a,b){return this.$ti.i("4?").a(this.a.h(0,b))},
U(a,b){return this.$ti.i("4?").a(this.a.U(0,b))},
X(a,b){this.a.X(0,new A.dk(this,this.$ti.i("~(3,4)").a(b)))},
gR(){var t=this.$ti
return A.hh(this.a.gR(),t.c,t.y[2])},
gad(){var t=this.$ti
return A.hh(this.a.gad(),t.y[1],t.y[3])},
gq(a){var t=this.a
return t.gq(t)},
gB(a){var t=this.a
return t.gB(t)},
gL(a){var t=this.a
return t.gL(t)},
gV(){return this.a.gV().ah(0,new A.dj(this),this.$ti.i("u<3,4>"))}}
A.dk.prototype={
$2(a,b){var t=this.a.$ti
t.c.a(a)
t.y[1].a(b)
this.b.$2(t.y[2].a(a),t.y[3].a(b))},
$S(){return this.a.$ti.i("~(1,2)")}}
A.dj.prototype={
$1(a){var t=this.a.$ti
t.i("u<1,2>").a(a)
return new A.u(t.y[2].a(a.a),t.y[3].a(a.b),t.i("u<3,4>"))},
$S(){return this.a.$ti.i("u<3,4>(u<1,2>)")}}
A.cJ.prototype={
u(a){return"LateInitializationError: "+this.a}}
A.ek.prototype={}
A.x.prototype={}
A.M.prototype={
gt(a){var t=this
return new A.K(t,t.gq(t),A.n(t).i("K<M.E>"))},
gB(a){return this.gq(this)===0},
gF(a){if(this.gq(this)===0)throw A.j(A.aj())
return this.P(0,0)},
A(a,b){var t,s,r=this
A.n(r).i("r(M.E)").a(b)
t=r.gq(r)
for(s=0;s<t;++s){if(b.$1(r.P(0,s)))return!0
if(t!==r.gq(r))throw A.j(A.N(r))}return!1},
I(a,b){var t,s,r,q=this,p=q.gq(q)
if(b.length!==0){if(p===0)return""
t=A.c(q.P(0,0))
if(p!==q.gq(q))throw A.j(A.N(q))
for(s=t,r=1;r<p;++r){s=s+b+A.c(q.P(0,r))
if(p!==q.gq(q))throw A.j(A.N(q))}return s.charCodeAt(0)==0?s:s}else{for(r=0,s="";r<p;++r){s+=A.c(q.P(0,r))
if(p!==q.gq(q))throw A.j(A.N(q))}return s.charCodeAt(0)==0?s:s}},
ah(a,b,c){var t=A.n(this)
return new A.L(this,t.E(c).i("1(M.E)").a(b),t.i("@<M.E>").E(c).i("L<1,2>"))}}
A.c2.prototype={
gbJ(){var t=J.a0(this.a),s=this.c
if(s==null||s>t)return t
return s},
gbS(){var t=J.a0(this.a),s=this.b
if(s>t)return t
return s},
gq(a){var t,s=J.a0(this.a),r=this.b
if(r>=s)return 0
t=this.c
if(t==null||t>=s)return s-r
return t-r},
P(a,b){var t=this,s=t.gbS()+b
if(b<0||s>=t.gbJ())throw A.j(A.hi(b,t.gq(0),t,"index"))
return J.hU(t.a,s)},
ci(a){var t,s,r,q=this,p=q.b,o=q.a,n=J.Q(o),m=n.gq(o),l=q.c
if(l!=null&&l<m)m=l
t=m-p
if(t<=0){o=J.i7(0,q.$ti.c)
return o}s=A.ho(t,n.P(o,p),!0,q.$ti.c)
for(r=1;r<t;++r){B.b.j(s,r,n.P(o,p+r))
if(n.gq(o)<m)throw A.j(A.N(q))}return s}}
A.K.prototype={
gn(){var t=this.d
return t==null?this.$ti.c.a(t):t},
k(){var t,s=this,r=s.a,q=r.gq(r)
if(s.b!==q)throw A.j(A.N(r))
t=s.c
if(t>=q){s.d=null
return!1}s.d=r.P(0,t);++s.c
return!0},
$iy:1}
A.b7.prototype={
gt(a){return new A.b8(J.z(this.a),this.b,A.n(this).i("b8<1,2>"))},
gq(a){return J.a0(this.a)},
gB(a){return J.ai(this.a)},
gF(a){return this.b.$1(J.dg(this.a))}}
A.bP.prototype={$ix:1}
A.b8.prototype={
k(){var t=this,s=t.b
if(s.k()){t.a=t.c.$1(s.gn())
return!0}t.a=null
return!1},
gn(){var t=this.a
return t==null?this.$ti.y[1].a(t):t},
$iy:1}
A.L.prototype={
gq(a){return J.a0(this.a)},
P(a,b){return this.b.$1(J.hU(this.a,b))}}
A.W.prototype={
gt(a){return new A.c6(J.z(this.a),this.b,this.$ti.i("c6<1>"))}}
A.c6.prototype={
k(){var t,s
for(t=this.a,s=this.b;t.k();)if(s.$1(t.gn()))return!0
return!1},
gn(){return this.a.gn()},
$iy:1}
A.am.prototype={
gt(a){return new A.be(J.z(this.a),this.$ti.i("be<1>"))}}
A.be.prototype={
k(){var t,s
for(t=this.a,s=this.$ti.c;t.k();)if(s.b(t.gn()))return!0
return!1},
gn(){return this.$ti.c.a(this.a.gn())},
$iy:1}
A.b3.prototype={
gq(a){return J.a0(this.a)},
gB(a){return J.ai(this.a)},
gL(a){return J.dh(this.a)},
gF(a){return new A.d(this.b,J.dg(this.a))},
gt(a){return new A.aG(J.z(this.a),this.b,A.n(this).i("aG<1>"))}}
A.bO.prototype={$ix:1}
A.aG.prototype={
k(){if(++this.c>=0&&this.a.k())return!0
this.c=-2
return!1},
gn(){var t=this.c
return t>=0?new A.d(this.b+t,this.a.gn()):A.ay(A.aj())},
$iy:1}
A.c_.prototype={
gq(a){return J.a0(this.a)},
P(a,b){var t=this.a,s=J.Q(t)
return s.P(t,s.gq(t)-1-b)}}
A.cl.prototype={}
A.d.prototype={$r:"+(1,2)",$s:1}
A.cb.prototype={$r:"+alteracoes,texto(1,2)",$s:2}
A.cc.prototype={$r:"+(1,2,3)",$s:4}
A.cd.prototype={$r:"+ambientes,itens,marcacoes(1,2,3)",$s:5}
A.ce.prototype={$r:"+checklist,itens,opcionais,porItem,subitens(1,2,3,4,5)",$s:6}
A.bM.prototype={
M(a,b,c){var t=A.n(this)
return A.ig(this,t.c,t.y[1],b,c)},
gB(a){return this.gq(this)===0},
gL(a){return this.gq(this)!==0},
u(a){return A.hp(this)},
U(a,b){A.k0()},
gV(){return new A.bF(this.c7(),A.n(this).i("bF<u<1,2>>"))},
c7(){var t=this
return function(){var s=0,r=1,q=[],p,o,n,m,l
return function $async$gV(a,b,c){if(b===1){q.push(c)
s=r}for(;;)switch(s){case 0:p=t.gR(),p=p.gt(p),o=A.n(t),n=o.y[1],o=o.i("u<1,2>")
case 2:if(!p.k()){s=3
break}m=p.gn()
l=t.h(0,m)
s=4
return a.b=new A.u(m,l==null?n.a(l):l,o),1
case 4:s=2
break
case 3:return 0
case 1:return a.c=q.at(-1),3}}}},
aa(a,b,c,d){var t=A.E(c,d)
this.X(0,new A.dn(this,A.n(this).E(c).E(d).i("u<1,2>(3,4)").a(b),t))
return t},
$iA:1}
A.dn.prototype={
$2(a,b){var t=A.n(this.a),s=this.b.$2(t.c.a(a),t.y[1].a(b))
this.c.j(0,s.a,s.b)},
$S(){return A.n(this.a).i("~(1,2)")}}
A.H.prototype={
gq(a){return this.b.length},
gb7(){var t=this.$keys
if(t==null){t=Object.keys(this.a)
this.$keys=t}return t},
T(a){if(typeof a!="string")return!1
if("__proto__"===a)return!1
return this.a.hasOwnProperty(a)},
h(a,b){if(!this.T(b))return null
return this.b[this.a[b]]},
X(a,b){var t,s,r,q
this.$ti.i("~(1,2)").a(b)
t=this.gb7()
s=this.b
for(r=t.length,q=0;q<r;++q)b.$2(t[q],s[q])},
gR(){return new A.bg(this.gb7(),this.$ti.i("bg<1>"))},
gad(){return new A.bg(this.b,this.$ti.i("bg<2>"))}}
A.bg.prototype={
gq(a){return this.a.length},
gB(a){return 0===this.a.length},
gL(a){return 0!==this.a.length},
gt(a){var t=this.a
return new A.bh(t,t.length,this.$ti.i("bh<1>"))}}
A.bh.prototype={
gn(){var t=this.d
return t==null?this.$ti.c.a(t):t},
k(){var t=this,s=t.c
if(s>=t.b){t.d=null
return!1}t.d=t.a[s]
t.c=s+1
return!0},
$iy:1}
A.bN.prototype={
p(a,b){A.n(this).c.a(b)
A.k1()}}
A.I.prototype={
gq(a){return this.b},
gB(a){return this.b===0},
gL(a){return this.b!==0},
gt(a){var t,s=this,r=s.$keys
if(r==null){r=Object.keys(s.a)
s.$keys=r}t=r
return new A.bh(t,t.length,s.$ti.i("bh<1>"))},
m(a,b){if(typeof b!="string")return!1
if("__proto__"===b)return!1
return this.a.hasOwnProperty(b)}}
A.c0.prototype={}
A.eo.prototype={
a0(a){var t,s,r=this,q=new RegExp(r.a).exec(a)
if(q==null)return null
t=Object.create(null)
s=r.b
if(s!==-1)t.arguments=q[s+1]
s=r.c
if(s!==-1)t.argumentsExpr=q[s+1]
s=r.d
if(s!==-1)t.expr=q[s+1]
s=r.e
if(s!==-1)t.method=q[s+1]
s=r.f
if(s!==-1)t.receiver=q[s+1]
return t}}
A.bX.prototype={
u(a){return"Null check operator used on a null value"}}
A.cH.prototype={
u(a){var t,s=this,r="NoSuchMethodError: method not found: '",q=s.b
if(q==null)return"NoSuchMethodError: "+s.a
t=s.c
if(t==null)return r+q+"' ("+s.a+")"
return r+q+"' on '"+t+"' ("+s.a+")"}}
A.cY.prototype={
u(a){var t=this.a
return t.length===0?"Error":"Error: "+t}}
A.e2.prototype={
u(a){return"Throw of null ('"+(this.a===null?"null":"undefined")+"' from JavaScript)"}}
A.d6.prototype={
u(a){var t,s=this.b
if(s!=null)return s
s=this.a
t=s!==null&&typeof s==="object"?s.stack:null
return this.b=t==null?"":t}}
A.aU.prototype={
u(a){var t=this.constructor,s=t==null?null:t.name
return"Closure '"+A.jh(s==null?"unknown":s)+"'"},
$ib2:1,
gcn(){return this},
$C:"$1",
$R:1,
$D:null}
A.cv.prototype={$C:"$0",$R:0}
A.cw.prototype={$C:"$2",$R:2}
A.cX.prototype={}
A.cW.prototype={
u(a){var t=this.$static_name
if(t==null)return"Closure of unknown static method"
return"Closure '"+A.jh(t)+"'"}}
A.bt.prototype={
v(a,b){if(b==null)return!1
if(this===b)return!0
if(!(b instanceof A.bt))return!1
return this.$_target===b.$_target&&this.a===b.a},
gN(a){return(A.j9(this.a)^A.cO(this.$_target))>>>0},
u(a){return"Closure '"+this.$_name+"' of "+("Instance of '"+A.cP(this.a)+"'")}}
A.cT.prototype={
u(a){return"RuntimeError: "+this.a}}
A.aJ.prototype={
gq(a){return this.a},
gB(a){return this.a===0},
gL(a){return this.a!==0},
gR(){return new A.b6(this,A.n(this).i("b6<1>"))},
gad(){return new A.ak(this,A.n(this).i("ak<2>"))},
gV(){return new A.a2(this,A.n(this).i("a2<1,2>"))},
T(a){var t,s
if(typeof a=="string"){t=this.b
if(t==null)return!1
return t[a]!=null}else if(typeof a=="number"&&(a&0x3fffffff)===a){s=this.c
if(s==null)return!1
return s[a]!=null}else return this.c8(a)},
c8(a){var t=this.d
if(t==null)return!1
return this.aw(this.b6(t,a),a)>=0},
G(a,b){A.n(this).i("A<1,2>").a(b).X(0,new A.dG(this))},
h(a,b){var t,s,r,q,p=null
if(typeof b=="string"){t=this.b
if(t==null)return p
s=t[b]
r=s==null?p:s.b
return r}else if(typeof b=="number"&&(b&0x3fffffff)===b){q=this.c
if(q==null)return p
s=q[b]
r=s==null?p:s.b
return r}else return this.c9(b)},
c9(a){var t,s,r=this.d
if(r==null)return null
t=this.b6(r,a)
s=this.aw(t,a)
if(s<0)return null
return t[s].b},
j(a,b,c){var t,s,r=this,q=A.n(r)
q.c.a(b)
q.y[1].a(c)
if(typeof b=="string"){t=r.b
r.b2(t==null?r.b=r.aM():t,b,c)}else if(typeof b=="number"&&(b&0x3fffffff)===b){s=r.c
r.b2(s==null?r.c=r.aM():s,b,c)}else r.cb(b,c)},
cb(a,b){var t,s,r,q,p=this,o=A.n(p)
o.c.a(a)
o.y[1].a(b)
t=p.d
if(t==null)t=p.d=p.aM()
s=p.aU(a)
r=t[s]
if(r==null)t[s]=[p.aN(a,b)]
else{q=p.aw(r,a)
if(q>=0)r[q].b=b
else r.push(p.aN(a,b))}},
ao(a,b){var t,s,r=this,q=A.n(r)
q.c.a(a)
q.i("2()").a(b)
if(r.T(a)){t=r.h(0,a)
return t==null?q.y[1].a(t):t}s=b.$0()
r.j(0,a,s)
return s},
U(a,b){var t=this
if(typeof b=="string")return t.bb(t.b,b)
else if(typeof b=="number"&&(b&0x3fffffff)===b)return t.bb(t.c,b)
else return t.ca(b)},
ca(a){var t,s,r,q,p=this,o=p.d
if(o==null)return null
t=p.aU(a)
s=o[t]
r=p.aw(s,a)
if(r<0)return null
q=s.splice(r,1)[0]
p.be(q)
if(s.length===0)delete o[t]
return q.b},
X(a,b){var t,s,r=this
A.n(r).i("~(1,2)").a(b)
t=r.e
s=r.r
while(t!=null){b.$2(t.a,t.b)
if(s!==r.r)throw A.j(A.N(r))
t=t.c}},
b2(a,b,c){var t,s=A.n(this)
s.c.a(b)
s.y[1].a(c)
t=a[b]
if(t==null)a[b]=this.aN(b,c)
else t.b=c},
bb(a,b){var t
if(a==null)return null
t=a[b]
if(t==null)return null
this.be(t)
delete a[b]
return t.b},
b8(){this.r=this.r+1&1073741823},
aN(a,b){var t=this,s=A.n(t),r=new A.dK(s.c.a(a),s.y[1].a(b))
if(t.e==null)t.e=t.f=r
else{s=t.f
s.toString
r.d=s
t.f=s.c=r}++t.a
t.b8()
return r},
be(a){var t=this,s=a.d,r=a.c
if(s==null)t.e=r
else s.c=r
if(r==null)t.f=s
else r.d=s;--t.a
t.b8()},
aU(a){return J.ap(a)&1073741823},
b6(a,b){return a[this.aU(b)]},
aw(a,b){var t,s
if(a==null)return-1
t=a.length
for(s=0;s<t;++s)if(J.P(a[s].a,b))return s
return-1},
u(a){return A.hp(this)},
aM(){var t=Object.create(null)
t["<non-identifier-key>"]=t
delete t["<non-identifier-key>"]
return t},
$iic:1}
A.dG.prototype={
$2(a,b){var t=this.a,s=A.n(t)
t.j(0,s.c.a(a),s.y[1].a(b))},
$S(){return A.n(this.a).i("~(1,2)")}}
A.dK.prototype={}
A.b6.prototype={
gq(a){return this.a.a},
gB(a){return this.a.a===0},
gt(a){var t=this.a
return new A.b5(t,t.r,t.e,this.$ti.i("b5<1>"))}}
A.b5.prototype={
gn(){return this.d},
k(){var t,s=this,r=s.a
if(s.b!==r.r)throw A.j(A.N(r))
t=s.c
if(t==null){s.d=null
return!1}else{s.d=t.a
s.c=t.c
return!0}},
$iy:1}
A.ak.prototype={
gq(a){return this.a.a},
gB(a){return this.a.a===0},
gt(a){var t=this.a
return new A.a9(t,t.r,t.e,this.$ti.i("a9<1>"))}}
A.a9.prototype={
gn(){return this.d},
k(){var t,s=this,r=s.a
if(s.b!==r.r)throw A.j(A.N(r))
t=s.c
if(t==null){s.d=null
return!1}else{s.d=t.b
s.c=t.c
return!0}},
$iy:1}
A.a2.prototype={
gq(a){return this.a.a},
gB(a){return this.a.a===0},
gt(a){var t=this.a
return new A.b4(t,t.r,t.e,this.$ti.i("b4<1,2>"))}}
A.b4.prototype={
gn(){var t=this.d
t.toString
return t},
k(){var t,s=this,r=s.a
if(s.b!==r.r)throw A.j(A.N(r))
t=s.c
if(t==null){s.d=null
return!1}else{s.d=new A.u(t.a,t.b,s.$ti.i("u<1,2>"))
s.c=t.c
return!0}},
$iy:1}
A.ac.prototype={
u(a){return this.bd(!1)},
bd(a){var t,s,r,q,p,o=this.bL(),n=this.ap(),m=(a?"Record ":"")+"("
for(t=o.length,s="",r=0;r<t;++r,s=", "){m+=s
q=o[r]
if(typeof q=="string")m=m+q+": "
if(!(r<n.length))return A.i(n,r)
p=n[r]
m=a?m+A.iq(p):m+A.c(p)}m+=")"
return m.charCodeAt(0)==0?m:m},
bL(){var t,s=this.$s
while($.ex.length<=s)B.b.p($.ex,null)
t=$.ex[s]
if(t==null){t=this.bF()
B.b.j($.ex,s,t)}return t},
bF(){var t,s,r,q=this.$r,p=q.indexOf("("),o=q.substring(1,p),n=q.substring(p),m=n==="()"?0:n.replace(/[^,]/g,"").length+1,l=A.a(new Array(m),u.B)
for(t=0;t<m;++t)l[t]=t
if(o!==""){s=o.split(",")
t=s.length
for(r=m;t>0;){--r;--t
B.b.j(l,r,s[t])}}l=A.kg(l,!1,u.K)
l.$flags=3
return l}}
A.bk.prototype={
ap(){return[this.a,this.b]},
v(a,b){if(b==null)return!1
return b instanceof A.bk&&this.$s===b.$s&&J.P(this.a,b.a)&&J.P(this.b,b.b)},
gN(a){return A.e3(this.$s,this.a,this.b,B.l)}}
A.bl.prototype={
ap(){return[this.a,this.b,this.c]},
v(a,b){var t=this
if(b==null)return!1
return b instanceof A.bl&&t.$s===b.$s&&J.P(t.a,b.a)&&J.P(t.b,b.b)&&J.P(t.c,b.c)},
gN(a){var t=this
return A.e3(t.$s,t.a,t.b,t.c)}}
A.bE.prototype={
ap(){return this.a},
v(a,b){if(b==null)return!1
return b instanceof A.bE&&this.$s===b.$s&&A.kE(this.a,b.a)},
gN(a){return A.e3(this.$s,A.kj(this.a),B.l,B.l)}}
A.aI.prototype={
u(a){return"RegExp/"+this.a+"/"+this.b.flags},
gb9(){var t=this,s=t.c
if(s!=null)return s
s=t.b
return t.c=A.hk(t.a,s.multiline,!s.ignoreCase,s.unicode,s.dotAll,"g")},
gbM(){var t=this,s=t.d
if(s!=null)return s
s=t.b
return t.d=A.hk(t.a,s.multiline,!s.ignoreCase,s.unicode,s.dotAll,"y")},
bG(){var t,s=this.a
if(!B.a.m(s,"("))return!1
t=this.b.unicode?"u":""
return new RegExp("(?:)|"+s,t).exec("").length>1},
ag(a){var t=this.b.exec(a)
if(t==null)return null
return new A.bD(t)},
ar(a,b,c){var t=b.length
if(c>t)throw A.j(A.T(c,0,t,null,null))
return new A.d_(this,b,c)},
Z(a,b){return this.ar(0,b,0)},
aL(a,b){var t,s=this.gb9()
if(s==null)s=A.eB(s)
s.lastIndex=b
t=s.exec(a)
if(t==null)return null
return new A.bD(t)},
bK(a,b){var t,s=this.gbM()
if(s==null)s=A.eB(s)
s.lastIndex=b
t=s.exec(a)
if(t==null)return null
return new A.bD(t)},
az(a,b,c){if(c<0||c>b.length)throw A.j(A.T(c,0,b.length,null,null))
return this.bK(b,c)},
$ib9:1,
$ibz:1}
A.bD.prototype={
ga4(){return this.b.index},
ga8(){var t=this.b
return t.index+t[0].length},
J(a){var t=this.b
if(!(a<t.length))return A.i(t,a)
return t[a]},
h(a,b){var t=this.b
if(!(b<t.length))return A.i(t,b)
return t[b]},
gb_(){return this.b.length-1},
$iau:1,
$iaK:1}
A.d_.prototype={
gt(a){return new A.bf(this.a,this.b,this.c)}}
A.bf.prototype={
gn(){var t=this.d
return t==null?u.F.a(t):t},
k(){var t,s,r,q,p,o,n=this,m=n.b
if(m==null)return!1
t=n.c
s=m.length
if(t<=s){r=n.a
q=r.aL(m,t)
if(q!=null){n.d=q
p=q.ga8()
if(q.b.index===p){t=!1
if(r.b.unicode){r=n.c
o=r+1
if(o<s){if(!(r>=0&&r<s))return A.i(m,r)
r=m.charCodeAt(r)
if(r>=55296&&r<=56319){if(!(o>=0))return A.i(m,o)
t=m.charCodeAt(o)
t=t>=56320&&t<=57343}}}p=(t?p+1:p)+1}n.c=p
return!0}}n.b=n.d=null
return!1},
$iy:1}
A.bC.prototype={
ga8(){return this.a+this.c.length},
h(a,b){if(b!==0)throw A.j(A.e8(b,null))
return this.c},
gb_(){return 0},
J(a){if(a!==0)A.ay(A.e8(a,null))
return this.c},
$iau:1,
ga4(){return this.a}}
A.d7.prototype={
gt(a){return new A.d8(this.a,this.b,this.c)},
gF(a){var t=this.b,s=this.a.indexOf(t,this.c)
if(s>=0)return new A.bC(s,t)
throw A.j(A.aj())}}
A.d8.prototype={
k(){var t,s,r=this,q=r.c,p=r.b,o=p.length,n=r.a,m=n.length
if(q+o>m){r.d=null
return!1}t=n.indexOf(p,q)
if(t<0){r.c=m+1
r.d=null
return!1}s=t+o
r.d=new A.bC(t,p)
r.c=s===r.c?s+1:s
return!0},
gn(){var t=this.d
t.toString
return t},
$iy:1}
A.al.prototype={
i(a){return A.ck(v.typeUniverse,this,a)},
E(a){return A.iG(v.typeUniverse,this,a)}}
A.d2.prototype={}
A.ey.prototype={
u(a){return A.ad(this.a,null)}}
A.d1.prototype={
u(a){return this.a}}
A.cg.prototype={}
A.aQ.prototype={
gn(){var t=this.b
return t==null?this.$ti.c.a(t):t},
bQ(a,b){var t,s,r
a=A.aw(a)
b=b
t=this.a
for(;;)try{s=t(this,a,b)
return s}catch(r){b=r
a=1}},
k(){var t,s,r,q,p=this,o=null,n=0
for(;;){t=p.d
if(t!=null)try{if(t.k()){p.b=t.gn()
return!0}else p.d=null}catch(s){o=s
n=1
p.d=null}r=p.bQ(n,o)
if(1===r)return!0
if(0===r){p.b=null
q=p.e
if(q==null||q.length===0){p.a=A.iA
return!1}if(0>=q.length)return A.i(q,-1)
p.a=q.pop()
n=0
o=null
continue}if(2===r){n=0
o=null
continue}if(3===r){o=p.c
p.c=null
q=p.e
if(q==null||q.length===0){p.b=null
p.a=A.iA
throw o
return!1}if(0>=q.length)return A.i(q,-1)
p.a=q.pop()
n=1
continue}throw A.j(A.it("sync*"))}return!1},
co(a){var t,s,r=this
if(a instanceof A.bF){t=a.a()
s=r.e
if(s==null)s=r.e=[]
B.b.p(s,r.a)
r.a=t
return 2}else{r.d=J.z(a)
return 2}},
$iy:1}
A.bF.prototype={
gt(a){return new A.aQ(this.a(),this.$ti.i("aQ<1>"))}}
A.aP.prototype={
gt(a){var t=this,s=new A.bi(t,t.r,A.n(t).i("bi<1>"))
s.c=t.e
return s},
gq(a){return this.a},
gB(a){return this.a===0},
gL(a){return this.a!==0},
m(a,b){var t,s
if(typeof b=="string"&&b!=="__proto__"){t=this.b
if(t==null)return!1
return u.br.a(t[b])!=null}else{s=this.bH(b)
return s}},
bH(a){var t=this.d
if(t==null)return!1
return this.b5(t[this.b4(a)],a)>=0},
gF(a){var t=this.e
if(t==null)throw A.j(A.it("No elements"))
return A.n(this).c.a(t.a)},
p(a,b){var t,s,r=this
A.n(r).c.a(b)
if(typeof b=="string"&&b!=="__proto__"){t=r.b
return r.b3(t==null?r.b=A.hu():t,b)}else if(typeof b=="number"&&(b&1073741823)===b){s=r.c
return r.b3(s==null?r.c=A.hu():s,b)}else return r.bD(b)},
bD(a){var t,s,r,q=this
A.n(q).c.a(a)
t=q.d
if(t==null)t=q.d=A.hu()
s=q.b4(a)
r=t[s]
if(r==null)t[s]=[q.aI(a)]
else{if(q.b5(r,a)>=0)return!1
r.push(q.aI(a))}return!0},
b3(a,b){A.n(this).c.a(b)
if(u.br.a(a[b])!=null)return!1
a[b]=this.aI(b)
return!0},
aI(a){var t=this,s=new A.d5(A.n(t).c.a(a))
if(t.e==null)t.e=t.f=s
else t.f=t.f.b=s;++t.a
t.r=t.r+1&1073741823
return s},
b4(a){return J.ap(a)&1073741823},
b5(a,b){var t,s
if(a==null)return-1
t=a.length
for(s=0;s<t;++s)if(J.P(a[s].a,b))return s
return-1},
$iid:1}
A.d5.prototype={}
A.bi.prototype={
gn(){var t=this.d
return t==null?this.$ti.c.a(t):t},
k(){var t=this,s=t.c,r=t.a
if(t.b!==r.r)throw A.j(A.N(r))
else if(s==null){t.d=null
return!1}else{t.d=t.$ti.i("1?").a(s.a)
t.c=s.b
return!0}},
$iy:1}
A.dL.prototype={
$2(a,b){this.a.j(0,this.b.a(a),this.c.a(b))},
$S:57}
A.D.prototype={
gt(a){return new A.K(this,this.gq(0),this.$ti.i("K<D.E>"))},
P(a,b){return this.$ti.y[1].a(J.hT(this.a,b))},
gB(a){return J.a0(this.a)===0},
gL(a){return J.a0(this.a)!==0},
gF(a){var t=this.a,s=J.Q(t)
if(s.gq(t)===0)throw A.j(A.aj())
return this.$ti.y[1].a(s.h(t,0))},
a5(a,b){var t,s,r,q,p=this.$ti
p.i("r(D.E)").a(b)
t=this.a
s=J.Q(t)
r=s.gq(t)
for(p=p.y[1],q=0;q<r;++q){if(!b.$1(p.a(s.h(t,q))))return!1
if(r!==s.gq(t))throw A.j(A.N(this))}return!0},
A(a,b){var t,s,r,q,p=this.$ti
p.i("r(D.E)").a(b)
t=this.a
s=J.Q(t)
r=s.gq(t)
for(p=p.y[1],q=0;q<r;++q){if(b.$1(p.a(s.h(t,q))))return!0
if(r!==s.gq(t))throw A.j(A.N(this))}return!1},
aZ(a,b){return new A.am(this,b.i("am<0>"))},
ah(a,b,c){var t=this.$ti
return new A.L(this,t.E(c).i("1(D.E)").a(b),t.i("@<D.E>").E(c).i("L<1,2>"))},
an(a,b,c,d){var t,s,r,q,p,o
d.a(b)
t=this.$ti
t.E(d).i("1(1,D.E)").a(c)
s=this.a
r=J.Q(s)
q=r.gq(s)
for(t=t.y[1],p=b,o=0;o<q;++o){p=c.$2(p,t.a(r.h(s,o)))
if(q!==r.gq(s))throw A.j(A.N(this))}return p},
p(a,b){var t,s,r,q=this.$ti
q.i("D.E").a(b)
t=this.a
s=J.Q(t)
r=s.gq(t)
s.sq(t,r+1)
s.j(t,r,q.c.a(q.y[1].a(b)))},
au(a,b){return new A.aB(this,this.$ti.i("@<D.E>").E(b).i("aB<1,2>"))},
W(a,b){var t,s=this.$ti
s.i("l(D.E,D.E)?").a(b)
t=b==null?A.lV():b
A.cV(this,0,J.a0(this.a)-1,t,s.i("D.E"))},
u(a){return A.hj(this,"[","]")}}
A.v.prototype={
M(a,b,c){var t=A.n(this)
return A.ig(this,t.i("v.K"),t.i("v.V"),b,c)},
X(a,b){var t,s,r,q=A.n(this)
q.i("~(v.K,v.V)").a(b)
for(t=this.gR(),t=t.gt(t),q=q.i("v.V");t.k();){s=t.gn()
r=this.h(0,s)
b.$2(s,r==null?q.a(r):r)}},
gV(){return this.gR().ah(0,new A.dM(this),A.n(this).i("u<v.K,v.V>"))},
aa(a,b,c,d){var t,s,r,q,p,o=A.n(this)
o.E(c).E(d).i("u<1,2>(v.K,v.V)").a(b)
t=A.E(c,d)
for(s=this.gR(),s=s.gt(s),o=o.i("v.V");s.k();){r=s.gn()
q=this.h(0,r)
p=b.$2(r,q==null?o.a(q):q)
t.j(0,p.a,p.b)}return t},
cg(a,b){var t,s,r,q,p,o=this,n=A.n(o)
n.i("r(v.K,v.V)").a(b)
t=A.a([],n.i("p<v.K>"))
for(s=o.gR(),s=s.gt(s),n=n.i("v.V");s.k();){r=s.gn()
q=o.h(0,r)
if(b.$2(r,q==null?n.a(q):q))B.b.p(t,r)}for(n=t.length,p=0;p<t.length;t.length===n||(0,A.o)(t),++p)o.U(0,t[p])},
gq(a){var t=this.gR()
return t.gq(t)},
gB(a){var t=this.gR()
return t.gB(t)},
gL(a){var t=this.gR()
return t.gL(t)},
gad(){return new A.c9(this,A.n(this).i("c9<v.K,v.V>"))},
u(a){return A.hp(this)},
$iA:1}
A.dM.prototype={
$1(a){var t=this.a,s=A.n(t)
s.i("v.K").a(a)
t=t.h(0,a)
if(t==null)t=s.i("v.V").a(t)
return new A.u(a,t,s.i("u<v.K,v.V>"))},
$S(){return A.n(this.a).i("u<v.K,v.V>(v.K)")}}
A.dN.prototype={
$2(a,b){var t,s=this.a
if(!s.a)this.b.a+=", "
s.a=!1
s=this.b
t=A.c(a)
s.a=(s.a+=t)+": "
t=A.c(b)
s.a+=t},
$S:15}
A.c9.prototype={
gq(a){var t=this.a
return t.gq(t)},
gB(a){var t=this.a
return t.gB(t)},
gL(a){var t=this.a
return t.gL(t)},
gF(a){var t=this.a,s=t.gR()
s=t.h(0,s.gF(s))
return s==null?this.$ti.y[1].a(s):s},
gt(a){var t=this.a,s=t.gR()
return new A.ca(s.gt(s),t,this.$ti.i("ca<1,2>"))}}
A.ca.prototype={
k(){var t=this,s=t.a
if(s.k()){t.c=t.b.h(0,s.gn())
return!0}t.c=null
return!1},
gn(){var t=this.c
return t==null?this.$ti.y[1].a(t):t},
$iy:1}
A.aW.prototype={
gB(a){return this.gq(this)===0},
gL(a){return this.gq(this)!==0},
G(a,b){var t
for(t=J.z(A.n(this).i("h<1>").a(b));t.k();)this.p(0,t.gn())},
u(a){return A.hj(this,"{","}")},
gF(a){var t=this.gt(this)
if(!t.k())throw A.j(A.aj())
return t.gn()},
$ix:1,
$ih:1,
$ibb:1}
A.cf.prototype={}
A.d3.prototype={
h(a,b){var t,s=this.b
if(s==null)return this.c.h(0,b)
else if(typeof b!="string")return null
else{t=s[b]
return typeof t=="undefined"?this.bO(b):t}},
gq(a){return this.b==null?this.c.a:this.ae().length},
gB(a){return this.gq(0)===0},
gL(a){return this.gq(0)>0},
gR(){if(this.b==null){var t=this.c
return new A.b6(t,A.n(t).i("b6<1>"))}return new A.d4(this)},
gad(){var t,s=this
if(s.b==null){t=s.c
return new A.ak(t,A.n(t).i("ak<2>"))}return A.dO(s.ae(),new A.es(s),u.N,u.z)},
T(a){if(this.b==null)return this.c.T(a)
if(typeof a!="string")return!1
return Object.prototype.hasOwnProperty.call(this.a,a)},
U(a,b){if(this.b!=null&&!this.T(b))return null
return this.bV().U(0,b)},
X(a,b){var t,s,r,q,p=this
u.cA.a(b)
if(p.b==null)return p.c.X(0,b)
t=p.ae()
for(s=0;s<t.length;++s){r=t[s]
q=p.b[r]
if(typeof q=="undefined"){q=A.eM(p.a[r])
p.b[r]=q}b.$2(r,q)
if(t!==p.c)throw A.j(A.N(p))}},
ae(){var t=u.g.a(this.c)
if(t==null)t=this.c=A.a(Object.keys(this.a),u.s)
return t},
bV(){var t,s,r,q,p,o=this
if(o.b==null)return o.c
t=A.E(u.N,u.z)
s=o.ae()
for(r=0;q=s.length,r<q;++r){p=s[r]
t.j(0,p,o.h(0,p))}if(q===0)B.b.p(s,"")
else B.b.bZ(s)
o.a=o.b=null
return o.c=t},
bO(a){var t
if(!Object.prototype.hasOwnProperty.call(this.a,a))return null
t=A.eM(this.a[a])
return this.b[a]=t}}
A.es.prototype={
$1(a){return this.a.h(0,A.q(a))},
$S:36}
A.d4.prototype={
gq(a){return this.a.gq(0)},
P(a,b){var t=this.a
if(t.b==null)t=t.gR().P(0,b)
else{t=t.ae()
if(!(b>=0&&b<t.length))return A.i(t,b)
t=t[b]}return t},
gt(a){var t=this.a
if(t.b==null){t=t.gR()
t=t.gt(t)}else{t=t.ae()
t=new J.b_(t,t.length,A.B(t).i("b_<1>"))}return t}}
A.cx.prototype={}
A.cz.prototype={}
A.bU.prototype={
u(a){var t=A.cA(this.a)
return(this.b!=null?"Converting object to an encodable object failed:":"Converting object did not return an encodable object:")+" "+t}}
A.cI.prototype={
u(a){return"Cyclic error in JSON stringify"}}
A.dH.prototype={
am(a,b){var t=A.lC(a,this.gc4().a)
return t},
aQ(a,b){var t=A.kv(a,this.gc6().b,null)
return t},
gc6(){return B.aD},
gc4(){return B.aC}}
A.dJ.prototype={}
A.dI.prototype={}
A.eu.prototype={
bw(a){var t,s,r,q,p,o,n=a.length
for(t=this.c,s=0,r=0;r<n;++r){q=a.charCodeAt(r)
if(q>92){if(q>=55296){p=q&64512
if(p===55296){o=r+1
o=!(o<n&&(a.charCodeAt(o)&64512)===56320)}else o=!1
if(!o)if(p===56320){p=r-1
p=!(p>=0&&(a.charCodeAt(p)&64512)===55296)}else p=!1
else p=!0
if(p){if(r>s)t.a+=B.a.D(a,s,r)
s=r+1
p=A.S(92)
t.a+=p
p=A.S(117)
t.a+=p
p=A.S(100)
t.a+=p
p=q>>>8&15
p=A.S(p<10?48+p:87+p)
t.a+=p
p=q>>>4&15
p=A.S(p<10?48+p:87+p)
t.a+=p
p=q&15
p=A.S(p<10?48+p:87+p)
t.a+=p}}continue}if(q<32){if(r>s)t.a+=B.a.D(a,s,r)
s=r+1
p=A.S(92)
t.a+=p
switch(q){case 8:p=A.S(98)
t.a+=p
break
case 9:p=A.S(116)
t.a+=p
break
case 10:p=A.S(110)
t.a+=p
break
case 12:p=A.S(102)
t.a+=p
break
case 13:p=A.S(114)
t.a+=p
break
default:p=A.S(117)
t.a+=p
p=A.S(48)
t.a=(t.a+=p)+p
p=q>>>4&15
p=A.S(p<10?48+p:87+p)
t.a+=p
p=q&15
p=A.S(p<10?48+p:87+p)
t.a+=p
break}}else if(q===34||q===92){if(r>s)t.a+=B.a.D(a,s,r)
s=r+1
p=A.S(92)
t.a+=p
p=A.S(q)
t.a+=p}}if(s===0)t.a+=a
else if(s<n)t.a+=B.a.D(a,s,n)},
aH(a){var t,s,r,q
for(t=this.a,s=t.length,r=0;r<s;++r){q=t[r]
if(a==null?q==null:a===q)throw A.j(new A.cI(a,null))}B.b.p(t,a)},
aD(a){var t,s,r,q,p=this
if(p.bv(a))return
p.aH(a)
try{t=p.b.$1(a)
if(!p.bv(t)){r=A.ia(a,null,p.gba())
throw A.j(r)}r=p.a
if(0>=r.length)return A.i(r,-1)
r.pop()}catch(q){s=A.dd(q)
r=A.ia(a,s,p.gba())
throw A.j(r)}},
bv(a){var t,s,r=this
if(typeof a=="number"){if(!isFinite(a))return!1
r.c.a+=B.e.u(a)
return!0}else if(a===!0){r.c.a+="true"
return!0}else if(a===!1){r.c.a+="false"
return!0}else if(a==null){r.c.a+="null"
return!0}else if(typeof a=="string"){t=r.c
t.a+='"'
r.bw(a)
t.a+='"'
return!0}else if(u.j.b(a)){r.aH(a)
r.cl(a)
t=r.a
if(0>=t.length)return A.i(t,-1)
t.pop()
return!0}else if(u.f.b(a)){r.aH(a)
s=r.cm(a)
t=r.a
if(0>=t.length)return A.i(t,-1)
t.pop()
return s}else return!1},
cl(a){var t,s,r=this.c
r.a+="["
t=J.Q(a)
if(t.gL(a)){this.aD(t.h(a,0))
for(s=1;s<t.gq(a);++s){r.a+=","
this.aD(t.h(a,s))}}r.a+="]"},
cm(a){var t,s,r,q,p,o,n=this,m={}
if(a.gB(a)){n.c.a+="{}"
return!0}t=a.gq(a)*2
s=A.ho(t,null,!1,u.X)
r=m.a=0
m.b=!0
a.X(0,new A.ev(m,s))
if(!m.b)return!1
q=n.c
q.a+="{"
for(p='"';r<t;r+=2,p=',"'){q.a+=p
n.bw(A.q(s[r]))
q.a+='":'
o=r+1
if(!(o<t))return A.i(s,o)
n.aD(s[o])}q.a+="}"
return!0}}
A.ev.prototype={
$2(a,b){var t,s
if(typeof a!="string")this.a.b=!1
t=this.b
s=this.a
B.b.j(t,s.a++,a)
B.b.j(t,s.a++,b)},
$S:15}
A.et.prototype={
gba(){var t=this.c.a
return t.charCodeAt(0)==0?t:t}}
A.aD.prototype={
v(a,b){if(b==null)return!1
return b instanceof A.aD&&this.a===b.a&&this.b===b.b&&this.c===b.c},
gN(a){return A.e3(this.a,this.b,B.l,B.l)},
O(a,b){var t
u.dy.a(b)
t=B.d.O(this.a,b.a)
if(t!==0)return t
return B.d.O(this.b,b.b)},
bs(){var t=this
if(t.c)return new A.aD(t.a,t.b,!1)
return t},
bt(){var t=this
if(t.c)return t
return new A.aD(t.a,t.b,!0)},
u(a){var t=this,s=A.i1(A.cN(t)),r=A.aE(A.io(t)),q=A.aE(A.ij(t)),p=A.aE(A.ik(t)),o=A.aE(A.im(t)),n=A.aE(A.ip(t)),m=A.dp(A.il(t)),l=t.b,k=l===0?"":A.dp(l)
l=s+"-"+r
if(t.c)return l+"-"+q+" "+p+":"+o+":"+n+"."+m+k+"Z"
else return l+"-"+q+" "+p+":"+o+":"+n+"."+m+k},
br(){var t=this,s=A.cN(t)>=-9999&&A.cN(t)<=9999?A.i1(A.cN(t)):A.k3(A.cN(t)),r=A.aE(A.io(t)),q=A.aE(A.ij(t)),p=A.aE(A.ik(t)),o=A.aE(A.im(t)),n=A.aE(A.ip(t)),m=A.dp(A.il(t)),l=t.b,k=l===0?"":A.dp(l)
l=s+"-"+r
if(t.c)return l+"-"+q+"T"+p+":"+o+":"+n+"."+m+k+"Z"
else return l+"-"+q+"T"+p+":"+o+":"+n+"."+m+k},
$iaq:1}
A.dq.prototype={
$1(a){if(a==null)return 0
return A.cq(a)},
$S:12}
A.dr.prototype={
$1(a){var t,s,r
if(a==null)return 0
for(t=a.length,s=0,r=0;r<6;++r){s*=10
if(r<t){if(!(r<t))return A.i(a,r)
s+=a.charCodeAt(r)^48}}return s},
$S:12}
A.d0.prototype={
u(a){return this.af()},
$ibu:1}
A.J.prototype={}
A.ct.prototype={
u(a){var t=this.a
if(t!=null)return"Assertion failed: "+A.cA(t)
return"Assertion failed"}}
A.c4.prototype={}
A.aA.prototype={
gaK(){return"Invalid argument"+(!this.a?"(s)":"")},
gaJ(){return""},
u(a){var t=this,s=t.c,r=s==null?"":" ("+s+")",q=t.d,p=q==null?"":": "+q,o=t.gaK()+r+p
if(!t.a)return o
return o+t.gaJ()+": "+A.cA(t.gaV())},
gaV(){return this.b}}
A.bZ.prototype={
gaV(){return A.bm(this.b)},
gaK(){return"RangeError"},
gaJ(){var t,s=this.e,r=this.f
if(s==null)t=r!=null?": Not less than or equal to "+A.c(r):""
else if(r==null)t=": Not greater than or equal to "+A.c(s)
else if(r>s)t=": Not in inclusive range "+A.c(s)+".."+A.c(r)
else t=r<s?": Valid value range is empty":": Only valid value is "+A.c(s)
return t}}
A.cC.prototype={
gaV(){return A.aw(this.b)},
gaK(){return"RangeError"},
gaJ(){if(A.aw(this.b)<0)return": index must not be negative"
var t=this.f
if(t===0)return": no indices are valid"
return": index should be less than "+t},
gq(a){return this.f}}
A.c5.prototype={
u(a){return"Unsupported operation: "+this.a}}
A.bB.prototype={
u(a){return"Bad state: "+this.a}}
A.cy.prototype={
u(a){var t=this.a
if(t==null)return"Concurrent modification during iteration."
return"Concurrent modification during iteration: "+A.cA(t)+"."}}
A.c1.prototype={
u(a){return"Stack Overflow"},
$iJ:1}
A.er.prototype={
u(a){return"Exception: "+this.a}}
A.bQ.prototype={
u(a){var t=this.a,s=""!==t?"FormatException: "+t:"FormatException",r=this.b
if(typeof r=="string"){if(r.length>78)r=B.a.D(r,0,75)+"..."
return s+"\n"+r}else return s}}
A.h.prototype={
au(a,b){return A.hh(this,A.n(this).i("h.E"),b)},
ah(a,b,c){var t=A.n(this)
return A.dO(this,t.E(c).i("1(h.E)").a(b),t.i("h.E"),c)},
aZ(a,b){return new A.am(this,b.i("am<0>"))},
an(a,b,c,d){var t,s
d.a(b)
A.n(this).E(d).i("1(1,h.E)").a(c)
for(t=this.gt(this),s=b;t.k();)s=c.$2(s,t.gn())
return s},
a5(a,b){var t
A.n(this).i("r(h.E)").a(b)
for(t=this.gt(this);t.k();)if(!b.$1(t.gn()))return!1
return!0},
I(a,b){var t,s,r=this.gt(this)
if(!r.k())return""
t=J.aT(r.gn())
if(!r.k())return t
if(b.length===0){s=t
do s+=J.aT(r.gn())
while(r.k())}else{s=t
do s=s+b+J.aT(r.gn())
while(r.k())}return s.charCodeAt(0)==0?s:s},
A(a,b){var t
A.n(this).i("r(h.E)").a(b)
for(t=this.gt(this);t.k();)if(b.$1(t.gn()))return!0
return!1},
gq(a){var t,s=this.gt(this)
for(t=0;s.k();)++t
return t},
gB(a){return!this.gt(this).k()},
gL(a){return!this.gB(this)},
gF(a){var t=this.gt(this)
if(!t.k())throw A.j(A.aj())
return t.gn()},
P(a,b){var t,s
A.hr(b,"index")
t=this.gt(this)
for(s=b;t.k();){if(s===0)return t.gn();--s}throw A.j(A.hi(b,b-s,this,"index"))},
u(a){return A.k9(this,"(",")")}}
A.u.prototype={
u(a){return"MapEntry("+A.c(this.a)+": "+A.c(this.b)+")"}}
A.bW.prototype={
gN(a){return A.t.prototype.gN.call(this,0)},
u(a){return"null"}}
A.t.prototype={$it:1,
v(a,b){return this===b},
gN(a){return A.cO(this)},
u(a){return"Instance of '"+A.cP(this)+"'"},
gac(a){return A.me(this)},
toString(){return this.u(this)}}
A.cS.prototype={
gn(){return this.d},
k(){var t,s,r,q=this,p=q.b=q.c,o=q.a,n=o.length
if(p===n){q.d=-1
return!1}if(!(p<n))return A.i(o,p)
t=o.charCodeAt(p)
s=p+1
if((t&64512)===55296&&s<n){if(!(s<n))return A.i(o,s)
r=o.charCodeAt(s)
if((r&64512)===56320){q.c=s+1
q.d=A.kX(t,r)
return!0}}q.c=s
q.d=t
return!0},
$iy:1}
A.bd.prototype={
gq(a){return this.a.length},
u(a){var t=this.a
return t.charCodeAt(0)==0?t:t},
$ikq:1}
A.fr.prototype={
$1(a){return A.fb(this.a.h(0,u.C.a(a).a))},
$S:5}
A.fs.prototype={
$1(a){u.gy.a(a)
return a!=null&&a.fy.T("pintura")&&A.fb(this.a.h(0,a.a))},
$S:35}
A.bY.prototype={}
A.ar.prototype={}
A.Z.prototype={
ga9(){var t=this.f
if(!(t.length!==0)){t=this.d
t=B.b.m(B.h,t)?t:""}return t},
gab(){var t=this,s=t.d
if((B.b.m(B.h,s)?"":s)===s&&t.ga9()===t.f)s=t
else{if(B.b.m(B.h,s))s=""
s=new A.Z(t.a,t.b,t.c,s,t.e,t.ga9(),t.r,t.w,t.x,t.y,t.z,t.Q,t.as,t.at,t.ax)}return s},
aA(){var t,s,r,q,p,o=this.gab(),n=u.N,m=u.X,l=A.E(n,m)
l.j(0,"nome",o.a)
l.j(0,"quantidade",o.b)
t=o.c
if(t.length!==0)l.j(0,"material",t)
t=o.d
if(t.length!==0)l.j(0,"estado",t)
t=o.e
if(t.length!==0)l.j(0,"completude",t)
t=o.f
if(t.length!==0)l.j(0,"funcionamento",t)
t=o.r
if(t.length!==0)l.j(0,"lampada",t)
t=o.w
if(t>0)l.j(0,"lampadas",t)
t=o.x
if(t>0)l.j(0,"queimadas",t)
t=o.y
if(t.length!==0)l.j(0,"tipo",t)
t=o.z
if(t.length!==0)l.j(0,"marca",t)
t=o.Q
if(t.a!==0)l.j(0,"por_tipo",t)
t=o.as
if(t.length!==0)l.j(0,"variante",t)
t=o.at
if(t.length!==0)l.j(0,"obs",t)
t=o.ax
if(t.length!==0){s=A.a([],u.d)
for(r=t.length,q=0;q<t.length;t.length===r||(0,A.o)(t),++q){p=t[q]
s.push(A.G(["quantidade",p.a,"problema",p.b],n,m))}l.j(0,"excecoes",s)}return l},
aO(a,b,c){var t,s,r
u.gh.a(a)
t=this.gab()
s=b==null?t.f:b
r=a==null?t.ax:a
return new A.Z(t.a,c,t.c,t.d,t.e,s,t.r,t.w,t.x,t.y,t.z,t.Q,t.as,t.at,r).gab()},
c_(a){return this.aO(null,null,a)},
c0(a,b){return this.aO(a,null,b)},
c1(a,b){return this.aO(null,a,b)},
gak(){var t,s,r=A.a([],u.s)
for(t=this.Q,t=new A.a2(t,A.n(t).i("a2<1,2>")).gt(0);t.k();){s=t.d
r.push(s.a+"="+s.b)}r=B.b.I(r,",")
t=this.as
return r+(t.length===0?"":"|"+t)},
bo(a){var t,s,r,q,p,o,n=this,m=A.a([],u.s),l=n.d
if(B.b.m(B.h,l))l=""
l=[l,n.e]
t=l.length
s=n.a
r=n.b
q=0
for(;q<t;++q){p=l[q]
if(p.length!==0)o=B.ag.m(0,p)
else o=!1
if(o)m.push(A.eL(p,s,r))}l=n.r==="sem l\xe2mpada"
if((l?"":n.ga9()).length!==0)t=B.ag.m(0,l?"":n.ga9())
else t=!1
if(t)m.push(A.eL(l?"":n.ga9(),s,r))
return m}}
A.fU.prototype={
$1(a){return B.b.A(u.a.a(a),B.a.gaF(this.a))},
$S:2}
A.m.prototype={}
A.f9.prototype={
$1(a){return B.b.A(u.a.a(a),new A.fa(this.a))},
$S:2}
A.fa.prototype={
$1(a){var t
A.q(a)
t=this.a
return t===a||B.a.C(t,a+" ")},
$S:0}
A.fX.prototype={
$1(a){var t
A.q(a)
t=this.a
return t===a||B.a.C(t,a+" ")||B.a.C(t,a+"(")},
$S:0}
A.fY.prototype={
$1(a){var t=A.f("(^|\\s)"+A.bq(A.q(a))+"($|\\s)",!0,!1)
return t.b.test(this.a)},
$S:0}
A.fJ.prototype={
$1(a){return B.b.A(u.a.a(a),B.a.gal(this.a))},
$S:2}
A.h4.prototype={
$1(a){return B.b.A(u.a.a(a),B.a.gal(this.a))},
$S:2}
A.h2.prototype={
$1(a){return B.b.A(u.a.a(a),new A.h3(this.a))},
$S:2}
A.h3.prototype={
$1(a){var t
A.q(a)
t=this.a
return t===a||B.a.C(t,a+" ")},
$S:0}
A.h1.prototype={
$1(a){return B.a.C(this.a,A.q(a))},
$S:0}
A.ha.prototype={
$1(a){return u.o.a(a).a},
$S:17}
A.hb.prototype={
$1(a){return u.o.a(a).a},
$S:17}
A.fu.prototype={
$1(a){u._.a(a)
return a.a.length!==0&&a.b>0},
$S:6}
A.ft.prototype={
$2(a,b){return A.q(a)==="_componentes"&&J.ai(u.j.a(b))},
$S:34}
A.fm.prototype={
$1(a){u.x.a(a)
return""+a.a+"|"+a.b.toLowerCase()},
$S:8}
A.fD.prototype={
$1(a){u.x.a(a)
return""+a.a+"|"+a.b.toLowerCase()},
$S:8}
A.fE.prototype={
$0(){return A.a([],u.m)},
$S:16}
A.fF.prototype={
$1(a){u._.a(a)
return(a.r==="sem l\xe2mpada"?"":a.ga9()).length!==0&&a.ax.length===0},
$S:6}
A.fG.prototype={
$1(a){u.x.a(a)
return""+a.a+"|"+a.b.toLowerCase()},
$S:8}
A.fH.prototype={
$0(){return A.a([],u.m)},
$S:16}
A.fI.prototype={
$1(a){return B.a.m(A.q(a),",")},
$S:0}
A.eX.prototype={
$2(a,b){return A.aw(a)+u.x.a(b).a},
$S:29}
A.f7.prototype={
$0(){return this.a},
$S:9}
A.f8.prototype={
$2(a,b){var t,s,r,q,p
A.aw(a)
A.aw(b)
t=this.a
if(!(a>=0&&a<t.length))return A.i(t,a)
s=A.hD(t[a].a)
if(!(b>=0&&b<t.length))return A.i(t,b)
r=B.d.O(s,A.hD(t[b].a))
if(r!==0)return r
s=this.b
if(!(a<t.length))return A.i(t,a)
q=s.h(0,t[a].a.toLowerCase())
q.toString
if(!(b<t.length))return A.i(t,b)
t=s.h(0,t[b].a.toLowerCase())
t.toString
p=B.d.O(q,t)
return p!==0?p:B.d.O(a,b)},
$S:27}
A.eY.prototype={
$2(a,b){return A.aw(a)+u._.a(b).b},
$S:19}
A.eT.prototype={
$2(a,b){return A.aw(a)+u._.a(b).b},
$S:19}
A.eU.prototype={
$1(a){return A.a5(u._.a(a).a)},
$S:6}
A.eV.prototype={
$1(a){return B.a.C(u._.a(a).a.toLowerCase(),"l\xe2mpada")},
$S:6}
A.eW.prototype={
$1(a){var t=this.a?"l\xe2mpada":this.b
return A.eL(a,t,this.c)},
$S:4}
A.fv.prototype={
$1(a){var t=B.a.l(a),s=B.a.a3(t,A.f("\\s+",!0,!1)),r=B.b.gF(s),q=$.jH()
if(!q.b.test(r))return t
t=A.a([A.co(B.a.aB(r,A.f("[oa]s?$",!1,!1),"o"),this.a,this.b)],u.s)
B.b.G(t,A.c3(s,1,null,A.B(s).c))
return B.b.I(t," ")},
$S:4}
A.fq.prototype={
$1(a){var t=A.f("(?<![a-z\xe0-\xfa])("+a+")(?![a-z\xe0-\xfa])",!0,!0)
return t.b.test(this.a)},
$S:0}
A.f5.prototype={
$1(a){var t=u.F.a(a).b
if(0>=t.length)return A.i(t,0)
t=t[0]
t.toString
return t},
$S:21}
A.f6.prototype={
$1(a){return A.lx(this.a,u.F.a(a).b.index)},
$S:22}
A.dm.prototype={}
A.fw.prototype={
$1(a){var t=B.a.C(A.q(a),"Canto ")
return!t},
$S:0}
A.eE.prototype={
$1(a){return!A.lw(this.a,u.F.a(a).b.index)},
$S:22}
A.h6.prototype={
$1(a){return A.eC(this.a,A.q(a))},
$S:0}
A.h7.prototype={
$1(a){return A.eC(this.a,A.q(a))},
$S:0}
A.h0.prototype={
$1(a){return A.eC(this.a,A.q(a))},
$S:0}
A.eD.prototype={
$1(a){return A.eC(this.a,A.q(a))},
$S:0}
A.af.prototype={
af(){return"Falta."+this.b}}
A.aa.prototype={
gc5(){var t,s=this
switch(s.c.a){case 0:t=s.a.ga2()+" \u203a "+s.b.c+": sem descri\xe7\xe3o"
break
case 1:t=s.a.ga2()+" \u203a "+s.b.c+": sem foto"
break
case 2:t=s.a.ga2()+": nenhum item"
break
case 3:t=s.a.ga2()+" \u203a "+s.b.c+': texto cita "'+s.d+'", falta a foto'
break
case 4:t=s.a.ga2()+" \u203a "+s.b.c+': foto de "'+s.d+'" n\xe3o est\xe1 no texto'
break
case 5:t=s.a.ga2()+" \u203a "+s.b.c+": fotos em X incompletas ("+s.d+")"
break
case 6:t=s.a.ga2()+" \u203a "+s.b.c+": n\xe3o verificado na sa\xedda"
break
case 7:t=s.a.ga2()+" \u203a "+s.b.c+": altera\xe7\xe3o sem foto"
break
case 8:t=s.a.ga2()+" \u203a "+s.b.c+": "+s.d
break
case 9:t=s.d
break
default:t=null}return t}}
A.a_.prototype={
af(){return"TipoCampo."+this.b}}
A.fd.prototype={
$1(a){return u.ha.a(a).b===this.a},
$S:37}
A.fe.prototype={
$0(){return B.al},
$S:47}
A.R.prototype={
aj(a){var t=this.w,s=J.Q(t)
if(s.gB(t))return!0
return s.A(t,new A.e5(A.w(a)))},
ck(a){var t,s,r
if(B.a.l(a).length===0)return!0
t=new A.e6(A.w(a))
if(J.bs(this.y,t))return!1
s=this.x
r=J.Q(s)
return r.gB(s)||r.A(s,t)},
bj(a){var t=this.z,s=J.Q(t)
if(s.gB(t))return!1
return s.A(t,new A.e4(A.w(a)))}}
A.e5.prototype={
$1(a){var t=A.f("(^|[^a-z0-9])"+A.bq(A.w(A.q(a))),!0,!1)
return t.b.test(this.a)},
$S:0}
A.e6.prototype={
$1(a){var t=A.f("(^|[^a-z0-9])"+A.bq(A.w(A.q(a))),!0,!1)
return t.b.test(this.a)},
$S:0}
A.e4.prototype={
$1(a){var t=A.f("(^|[^a-z0-9])"+A.bq(A.w(A.q(a))),!0,!1)
return t.b.test(this.a)},
$S:0}
A.cR.prototype={
bY(a){var t=this.a
return new A.a2(t,A.n(t).i("a2<1,2>")).a5(0,new A.ei(u.G.a(a)))}}
A.ei.prototype={
$1(a){u.b.a(a)
return A.hN(this.a.h(0,a.a),a.b)},
$S:23}
A.fR.prototype={
$2(a,b){var t
A.q(a)
if(u.j.b(b)){t=J.jP(b,new A.fQ(),u.N)
t=A.a3(t,t.$ti.i("M.E"))}else t=A.a([A.c(b)],u.s)
return new A.u(a,t,u.b)},
$S:10}
A.fQ.prototype={
$1(a){return A.c(a)},
$S:26}
A.fn.prototype={
$1(a){u.b.a(a)
return A.hN(this.a.h(0,a.a),a.b)},
$S:23}
A.a7.prototype={
a6(a){var t,s,r,q,p=A.w(a)
for(t=this.d,s=t.length,r=0;r<t.length;t.length===s||(0,A.o)(t),++r){q=t[r]
if(A.w(q.a)===p)return q}return null}}
A.a6.prototype={
a1(a){var t,s,r,q
for(t=this.x,s=t.length,r=0;r<s;++r){q=t[r]
if(q.a===a)return q}return null},
gce(){var t,s,r,q=this.y
if(J.ai(q)){q=A.a([],u.s)
for(t=this.x,s=t.length,r=0;r<t.length;t.length===s||(0,A.o)(t),++r)q.push(t[r].a)}return q},
ai(a,b){var t,s
u.G.a(b)
if(a.c===B.O&&this.bn(a,b)==null)return!1
for(t=a.fx,t=new A.a2(t,A.n(t).i("a2<1,2>")).gt(0);t.k();){s=t.d
if(!A.hN(b.h(0,s.a),s.b))return!1}if(A.iY(a.fy,b))return!1
return!0},
bm(a,b,c,d,e){var t,s,r,q,p,o=new A.dv(u.G.a(e),c)
if(B.a.l(d).length!==0&&a.a!=="aparelho"){t=A.a([],u.p)
for(s=a.d,r=s.length,q=0;q<s.length;s.length===r||(0,A.o)(s),++q){p=s[q]
if(p.aj(d)&&!p.bj(d))t.push(p)}return o.$1(t)}if(B.a.l(b).length===0||!B.b.A(this.x,new A.du()))return o.$1(a.d)
if(!this.cf(b))return o.$1(a.d)
t=A.a([],u.p)
for(s=a.d,r=s.length,q=0;q<s.length;s.length===r||(0,A.o)(s),++q){p=s[q]
if(p.aj(b)&&!p.bj(b))t.push(p)}return o.$1(t)},
cd(a,b){return this.bm(a,b,"","",B.a9)},
cf(a){if(B.a.l(a).length===0)return!1
return B.b.A(this.x,new A.dx(a))},
bX(a,b,c){var t,s=null,r=a.k4
if(J.a0(r.a)===0)return!0
t=new A.R("",s,s,s,!1,s,s,r,B.c,B.c,B.c,s,B.L)
if(B.a.l(c).length!==0)return t.aj(c)
return t.aj(b)},
bn(a,b){var t,s,r,q,p
u.G.a(b)
t=a.p1
for(s=a.p2,r=s.length,q=0;q<s.length;s.length===r||(0,A.o)(s),++q){p=s[q]
if(p.bY(b)){t=p.b
break}}return t==="nenhuma"?null:t},
bi(a){var t=this.as,s=t.h(0,a)
t=s==null?t.h(0,"simples"):s
return t==null?B.a2:t}}
A.ds.prototype={
$1(a){var t
u.g.a(a)
t=a==null?B.f:a
return J.Y(t,u.N)},
$S:18}
A.dv.prototype={
$1(a){var t,s,r,q,p,o
u.fX.a(a)
t=A.a([],u.p)
for(s=a.length,r=this.a,q=this.b,p=0;p<a.length;a.length===s||(0,A.o)(a),++p){o=a[p]
if(!A.iY(o.as,r)&&o.ck(q))t.push(o)}return t},
$S:28}
A.du.prototype={
$1(a){return B.b.A(u.C.a(a).d,new A.dt())},
$S:5}
A.dt.prototype={
$1(a){return J.dh(u.o.a(a).w)},
$S:3}
A.dx.prototype={
$1(a){return B.b.A(u.C.a(a).d,new A.dw(this.a))},
$S:5}
A.dw.prototype={
$1(a){u.o.a(a)
return J.dh(a.w)&&a.aj(this.a)},
$S:3}
A.a8.prototype={}
A.dy.prototype={
gbN(){var t,s,r,q,p=this,o=p.r
if(o===$){t=A.a([],u.c2)
for(s=p.d,s=new A.a9(s,s.r,s.e,A.n(s).i("a9<2>"));s.k();){r=s.d
for(q=J.z(r.w);q.k();)t.push(new A.d(A.w(q.gn()),r))}B.b.W(t,new A.dE())
p.r!==$&&A.mN()
p.r=t
o=t}return o},
gaE(){var t=this.d.h(0,"generica")
return t==null?B.az:t},
aR(a){var t=this.w,s=t.h(0,a)
if(s==null){s=this.bC(a)
t.j(0,a,s)
t=s}else t=s
return t},
bC(a){var t,s,r,q,p=this,o=A.f("\\s+\\d+$",!0,!1),n=A.w(A.F(a,o,""))
if(n.length===0)return p.gaE()
for(o=p.d,o=new A.a9(o,o.r,o.e,A.n(o).i("a9<2>"));o.k();){t=o.d
if(J.bs(t.r,new A.dD(n)))return t}for(o=p.gbN(),t=o.length,s=0;s<o.length;o.length===t||(0,A.o)(o),++s){r=o[s]
q=r.b
if(A.h5(n,r.a,0))return q}return p.gaE()}}
A.dE.prototype={
$2(a,b){var t=u.eY
t.a(a)
return B.d.O(t.a(b).a.length,a.a.length)},
$S:30}
A.dB.prototype={
$1(a){var t
u.h.a(a)
t=a==null?B.u:a
return t.aa(0,new A.dC(),u.N,u.gA)},
$S:31}
A.dC.prototype={
$2(a,b){var t,s,r,q
A.q(a)
t=A.a([],u.v)
for(s=J.Y(u.j.a(b),u.P),r=s.$ti,s=new A.K(s,s.gq(0),r.i("K<D.E>")),r=r.i("D.E");s.k();){q=s.d
if(q==null)q=r.a(q)
t.push(new A.a8(A.q(q.h(0,"nome")),A.q(q.h(0,"hex"))))}return new A.u(a,t,u.eL)},
$S:32}
A.dz.prototype={
$2(a,b){A.q(a)
return new A.u(a,A.k6(a,u.P.a(b),this.a),u.gE)},
$S:33}
A.dA.prototype={
$2(a,b){return new A.u(A.q(a),J.Y(u.j.a(b),u.N),u.b)},
$S:10}
A.dD.prototype={
$1(a){return A.w(A.q(a))===this.a},
$S:0}
A.eK.prototype={
$1(a){var t,s=this.a,r=s.a1(a)
if(r!=null){t=this.b
s=s.ai(r,t)&&A.a4(t.h(0,a))}else s=!1
return s},
$S:0}
A.eF.prototype={
$1(a){var t,s,r
A.q(a)
t=this.a
s=t.a1(a)
r=this.b
if(A.a4(r.h(0,a)))t=s==null||t.ai(s,r)
else t=!1
return t},
$S:0}
A.eG.prototype={
$1(a){var t=a.J(1)
t.toString
return t},
$S:1}
A.eH.prototype={
$1(a){var t=a.J(1)
t.toString
return t},
$S:1}
A.eI.prototype={
$1(a){return"com "+A.c(a.J(1))+" e pintura"},
$S:1}
A.eJ.prototype={
$1(a){return"em "+A.c(a.J(1))},
$S:1}
A.fi.prototype={
$1(a){var t=this.a.d,s=B.b.aT(t,new A.fl(a))
return s<0?t.length:s},
$S:7}
A.fl.prototype={
$1(a){return A.w(u.o.a(a).a)===A.w(this.a)},
$S:3}
A.ff.prototype={
$2(a,b){var t
A.q(a)
A.q(b)
t=this.a
return J.cs(t.$1(a),t.$1(b))},
$S:11}
A.fg.prototype={
$1(a){return A.q(a).length!==0},
$S:0}
A.fj.prototype={
$1(a){var t=this.a.d,s=B.b.aT(t,new A.fk(a))
return s<0?t.length:s},
$S:7}
A.fk.prototype={
$1(a){return A.w(u.o.a(a).a)===A.w(this.a)},
$S:3}
A.fh.prototype={
$2(a,b){var t=u.fr
t.a(a)
t.a(b)
t=this.a
return J.cs(t.$1(a.a),t.$1(b.a))},
$S:25}
A.f1.prototype={
$1(a){var t=this.a.d,s=B.b.aT(t,new A.f2(a))
return s<0?t.length:s},
$S:7}
A.f2.prototype={
$1(a){return A.w(u.o.a(a).a)===A.w(this.a)},
$S:3}
A.f0.prototype={
$2(a,b){var t
A.q(a)
A.q(b)
t=this.a
return J.cs(t.$1(a),t.$1(b))},
$S:11}
A.fO.prototype={
$1(a){return B.a.l(A.q(a)).length!==0},
$S:0}
A.fx.prototype={
$1(a){var t
A.q(a)
if(!(a.length>1&&a===a.toUpperCase())){t=A.f("\\d",!0,!1)
t=t.b.test(a)}else t=!0
return t?a:a.toLowerCase()},
$S:4}
A.fy.prototype={
$1(a){var t,s,r=J.z(u.j.b(a)?a:[a]),q=this.a
while(r.k()){t=r.gn()
s=B.a.l(A.c(t==null?"":t))
if(s.length!==0&&!B.b.m(q,s))B.b.p(q,s)}},
$S:38}
A.fc.prototype={
$1(a){return typeof a=="number"?a>0:A.a4(a)},
$S:49}
A.fZ.prototype={
$1(a){var t,s
if(!B.a.m(a,"-"))return A.h_(a)
t=u.s
s=A.a(a.split("-"),t)
if(B.ju.m(0,B.b.gF(s).toLowerCase())){t=A.a3(B.b.aG(s,0,s.length-1),u.N)
t.push(A.h_(B.b.gaX(s)))
return B.b.I(t,"-")}t=A.a([A.h_(B.b.gF(s))],t)
B.b.G(t,A.c3(s,1,null,u.N))
return B.b.I(t,"-")},
$S:4}
A.at.prototype={}
A.fo.prototype={
$1(a){return B.b.A(u.a.a(a),new A.fp(this.a))},
$S:2}
A.fp.prototype={
$1(a){var t=A.f("(^|[^a-z0-9])"+A.bq(A.q(a)),!0,!1)
return t.b.test(this.a)},
$S:0}
A.dP.prototype={
b1(a1,a2,a3,a4){var t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0=u.a
a0.a(a1)
a0.a(a3)
t=A.hC(a2)
s=A.a([],u.bK)
a0=u.S
r=A.E(u.N,a0)
q=t.length===0
if(q){for(p=a3.length,o=0;o<p;++o)r.ao(a3[o],new A.dR(o))
for(n=0;n<a1.length;++n){m=B.eB.h(0,a1[n])
if(m==null)m=B.c
for(p=m.length,o=0;o<p;++o)r.ao(m[o],new A.dS(n,o))}}for(p=this.a,l=p.length,q=!q,k=B.b.gal(a1),j=u.s,i=u.dG,h=u.e,g=0;g<p.length;p.length===l||(0,A.o)(p),++g){f=p[g]
if(!f.b.A(0,k))continue
e=f.a
d=r.h(0,e)
if(d!=null){B.b.p(s,new A.d(d-1000,f))
continue}if(q){e=A.a([e],j)
B.b.G(e,f.c)
c=new A.L(e,i.a(A.mo()),h)
if(c.A(0,new A.dT(t)))b=0
else{if(!c.A(0,new A.dU(t)))continue
b=1}}else b=2
e=f.d?1:0
B.b.p(s,new A.d(b*2+e,f))}B.b.W(s,new A.dV())
q=A.a([],j)
for(a0=A.c3(s,0,A.j_(a4,"count",a0),u.l),p=a0.$ti,a0=new A.K(a0,a0.gq(0),p.i("K<M.E>")),p=p.i("M.E");a0.k();){a=a0.d
q.push((a==null?p.a(a):a).b.a)}return q},
bA(a,b,c){return this.b1(a,b,B.c,c)}}
A.dR.prototype={
$0(){return-500+this.a},
$S:9}
A.dS.prototype={
$0(){return this.a*100+this.b},
$S:9}
A.dT.prototype={
$1(a){return B.a.C(A.q(a),this.a)},
$S:0}
A.dU.prototype={
$1(a){return B.a.m(A.q(a),this.a)},
$S:0}
A.dV.prototype={
$2(a,b){var t,s=u.l
s.a(a)
s.a(b)
t=B.d.O(a.a,b.a)
return t!==0?t:B.a.O(a.b.a,b.b.a)},
$S:40}
A.az.prototype={
ga2(){var t=this.d,s=this.c
return t.length===0?s:s+" \u2013 "+t}}
A.a1.prototype={
bh(a,b){var t=this,s=a==null?t.x:a,r=b==null?t.at:b
return A.i5(t.b,t.Q,t.CW,t.r,s,t.ax,t.ay,t.w,r,t.a,t.e,t.c,t.y,t.as,t.f,t.d,t.cx,t.ch,t.z)},
c2(a){return this.bh(a,null)},
c3(a){return this.bh(null,a)}}
A.aC.prototype={
af(){return"Classificacao."+this.b}}
A.as.prototype={}
A.bV.prototype={
af(){return"ModeloAmbiente."+this.b}}
A.dW.prototype={
cc(a,b){var t,s
if(b===B.eK)return B.cV
t=this.c
s=t.h(0,a)
s=s==null?null:s.a[1]
if(s==null){t=t.h(0,this.aC(a))
t=t==null?null:t.a[1]}else t=s
return t==null?this.a:t},
aC(a){var t,s,r,q,p,o,n,m,l=this.bU(B.a.l(a)),k=this.c
if(k.T(l))return l
t=" "+A.hq(l)+" "
for(s=0;s<22;++s){r=B.bv[s]
q=r.a
if(!k.T(q))continue
if(J.bs(r.b,new A.e1(t)))return q}for(k=new A.b5(k,k.r,k.e,A.n(k).i("b5<1>")),p=null;k.k();){o=k.d
n=A.hq(o)
r=n.length
m=!1
if(r>=4)if(A.h5(t," "+n+" ",0))r=p==null||r>A.hq(p).length
else r=m
else r=m
if(r)p=o}return p==null?l:p},
bz(a,b){var t,s,r,q,p,o,n=this.c.h(0,this.aC(a)),m=n==null,l=u.N
if(m){t=A.cM(this.b,l)
s=t}else{t=n.a
r=A.cM(t[4],l)
r.G(0,t[2])
s=r}q=A.ih(b)
if(q==null||q==="porta"){m=A.a3(s,A.n(s).c)
return m}p=m?null:n.a[3].h(0,q)
m=A.cL(l)
l=p==null?B.eG.h(0,q):p
if(l!=null)m.G(0,l)
for(l=A.ew(s,s.r,A.n(s).c),t=l.$ti.c;l.k();){r=l.d
if(r==null)r=t.a(r)
o=$.jk().h(0,r)
o=o==null?null:o.m(0,q)
if(o!==!1)m.p(0,r)}m=A.a3(m,m.$ti.c)
return m},
bf(a,b){var t,s=A.ih(b)
if(s==null)return B.c
t=this.c.h(0,this.aC(a))
t=t==null?null:t.a[0].h(0,s)
return t==null?B.c:t},
bU(a){if(this.c.T(a))return a
return B.a.aB(a,A.f(" \\d+$",!0,!1),"")}}
A.dY.prototype={
$1(a){var t,s,r,q,p=A.a([],u.k)
for(t=J.Y(a,u.P),s=t.$ti,t=new A.K(t,t.gq(0),s.i("K<D.E>")),s=s.i("D.E");t.k();){r=t.d
if(r==null)r=s.a(r)
q=A.q(r.h(0,"nome"))
r=A.aR(r.h(0,"cantos"))
p.push(new A.as(q,r===!0))}return p},
$S:41}
A.e0.prototype={
$1(a){return a==null?B.c:J.Y(u.j.a(a),u.N)},
$S:18}
A.dZ.prototype={
$1(a){return a==null?B.L:u.P.a(a).aa(0,new A.e_(this.a),u.N,u.a)},
$S:42}
A.e_.prototype={
$2(a,b){return new A.u(A.q(a),this.a.$1(b),u.b)},
$S:10}
A.dX.prototype={
$2(a,b){var t,s,r,q,p
A.q(a)
u.P.a(b)
t=b.h(0,"itens")==null?null:this.a.$1(u.j.a(b.h(0,"itens")))
s=this.b
r=s.$1(b.h(0,"subitens"))
s=s.$1(b.h(0,"subitens_opcionais"))
q=this.c
p=q.$1(b.h(0,"subitens_por_item"))
return new A.u(a,new A.ce([q.$1(b.h(0,"checklist_por_item")),t,s,p,r]),u.aW)},
$S:43}
A.e1.prototype={
$1(a){return B.a.m(this.a," "+A.q(a)+" ")},
$S:0}
A.fB.prototype={
$1(a){return A.q(a).length!==0},
$S:0}
A.fC.prototype={
$0(){return""},
$S:44}
A.ej.prototype={}
A.e9.prototype={
aP(a){var t,s,r,q,p,o,n=null,m=A.a([],u.s),l=$.hR(),k=B.a.l(A.F(a,l," "))
for(l=$.ju(),t=l.length,s=u.I,r=u.A,q=0;q<l.length;l.length===t||(0,A.o)(l),++q){p={}
o=l[q]
p.a=null
p.a=o.b
k=A.ao(k,o.a,r.a(s.a(new A.eb(p,m))),n)}l=A.ao(A.ao(A.ao(A.ao(A.ao(k,$.jr(),r.a(s.a(new A.ec(m))),n),$.jq(),r.a(s.a(new A.ed(m))),n),$.jp(),r.a(s.a(new A.ee(m))),n),$.jl(),r.a(s.a(new A.ef())),n),$.jt(),r.a(s.a(new A.eg())),n)
t=$.js()
l=A.F(l,t,".")
t=$.hR()
k=A.ao(B.a.l(A.F(l,t," ")),$.jn(),r.a(s.a(new A.eh())),n)
if(k.length!==0){k=A.hB(k)
l=$.jm()
if(!l.b.test(k))k+="."}return new A.ej(k,m,this.bW(k))},
bW(a){var t,s,r,q,p,o=A.a([],u.s),n=A.f("[a-z\xe0-\xfa]+",!1,!0).Z(0,a),m=A.n(n),l=A.dO(n,m.i("b(h.E)").a(new A.ea()),m.i("h.E"),u.N)
for(n=A.n(l),m=new A.b8(J.z(l.a),l.b,n.i("b8<1,2>")),n=n.y[1];m.k();){t=m.a
if(t==null)t=n.a(t)
if(t.length>=4){s=A.f("[aeiouy\xe1\xe9\xed\xf3\xfa\xe2\xea\xf4\xe3\xf5\xe0]",!0,!1)
r=!s.b.test(t)}else r=!1
s=A.f("(..)\\1\\1",!0,!1)
q=s.b.test(t)
if(r||q)B.b.p(o,'Palavra sem sentido: "'+t+'"')}for(n=$.jo(),m=n.length,p=0;p<n.length;n.length===m||(0,A.o)(n),++p){t=n[p]
if(t.b.b.test(a))B.b.p(o,'"'+t.a+'" n\xe3o \xe9 termo oficial \u2014 use novo, em bom estado, com desgastes ou danificado')}return o}}
A.eb.prototype={
$1(a){var t,s,r,q=this.a.a
for(t=1;t<=a.gb_();++t){s=a.J(t)
if(s==null)s=""
q=A.F(q,"$"+t,s)}r=a.J(0)
s=r.length
if(s!==0){if(0>=s)return A.i(r,0)
s=r[0]
s=s!==s.toLowerCase()&&q!==q.toUpperCase()}else s=!1
if(s)q=A.hB(q)
if(r!==q)B.b.p(this.b,'"'+r+'" \u203a "'+q+'"')
return q},
$S:1}
A.ec.prototype={
$1(a){var t
B.b.p(this.a,'"'+A.c(a.J(0))+'" \u203a "'+A.c(a.J(1))+'"')
t=a.J(1)
t.toString
return t},
$S:1}
A.ed.prototype={
$1(a){var t=B.b.m(B.y,a.J(1).toLowerCase())&&B.b.m(B.y,a.J(2).toLowerCase()),s=a.J(1),r=a.J(2),q=a.J(3),p=t?"as":"os",o=A.c(s)+" e "+A.c(r)+" "+A.c(q)+p
B.b.p(this.a,'"'+A.c(a.J(0))+'" \u203a "'+o+'"')
return o},
$S:1}
A.ee.prototype={
$1(a){var t,s,r=a.J(1)
r.toString
t=A.cq(r)
r=a.J(2)
r.toString
s=A.ax(t,A.a5(r))+" "+r
B.b.p(this.a,'"'+A.c(a.J(0))+'" \u203a "'+s+'"')
return s},
$S:1}
A.ef.prototype={
$1(a){var t=a.J(1)
t.toString
return t},
$S:1}
A.eg.prototype={
$1(a){return A.c(a.J(1))+" "},
$S:1}
A.eh.prototype={
$1(a){return A.c(a.J(1))+a.J(2).toUpperCase()},
$S:1}
A.ea.prototype={
$1(a){var t=u.F.a(a).b
if(0>=t.length)return A.i(t,0)
return t[0].toLowerCase()},
$S:21}
A.en.prototype={
$2(a,b){var t=u.fz
t.a(a)
return B.d.O(t.a(b).a.length,a.a.length)},
$S:45}
A.em.prototype={
$1(a){var t,s,r,q=this,p=a.J(0)
p.toString
t=q.b
if(t>0&&a.ga4()>=t&&B.a.D(q.c,a.ga4()-t,a.ga4()+p.length).toLowerCase()===B.a.D(q.d,0,t+q.a.b.length))return p
t=q.e
if(t&&a.ga4()>0)return p
s=q.a.a
if(0>=p.length)return A.i(p,0)
r=p[0]
if(r!==r.toLowerCase())s=A.hB(s)
else if(!A.kr(q.f)&&!t){t=s.length
if(!(t===0)){if(0>=t)return A.i(s,0)
s=s[0].toLowerCase()+B.a.K(s,1)}}if(s!==p)B.b.p(q.r,'"'+p+'" \u203a "'+s+'"')
return s},
$S:1}
A.bA.prototype={}
A.hc.prototype={
$2(a,b){var t,s,r,q,p,o,n
if(a<=0)return-1
for(t=b.split(""),s=t.length,r=this.a,q=a-1,p=-1,o=0;o<s;++o){n=B.a.bl(r,t[o],q)
if(n>p)p=n}return p},
$S:46}
A.hd.prototype={
$1(a){return A.q(a).length!==0},
$S:0}
A.he.prototype={
$1(a){return B.js.m(0,A.q(a).toLowerCase())},
$S:0}
A.h8.prototype={
$4$antigo(a,b,c,d){var t,s,r,q,p,o,n,m,l,k=this,j=A.iJ(a)
if(j.length===0||B.b.A(k.a,new A.h9(j)))return
B.b.p(k.a,j)
t=c+":"
s=t+j
r=d.length===0?s:t+A.iJ(d)
t=k.b
q=t.h(0,s)
if(q==null)q=t.h(0,r)
p=u.f.b(q)?q.M(0,u.N,u.X):null
t=p==null
o=J.P(t?null:p.$ti.i("4?").a(p.a.h(0,"removido")),!0)
if(o&&!k.c)return
t=t?null:p.$ti.i("4?").a(p.a.h(0,"reparo"))
n=B.a.l(A.c(t==null?"":t))
t=k.f
m=k.e.h(0,t.a)
if(m==null)m=""
l=n.length===0?b:n
B.b.p(k.d,A.km(m,k.r,t,a,l,s,c,o,b))},
$3(a,b,c){return this.$4$antigo(a,b,c,"")},
$S:59}
A.h9.prototype={
$1(a){var t
A.q(a)
t=this.a
return B.a.m(a,t)||B.a.m(t,a)},
$S:0}
A.bc.prototype={
af(){return"SituacaoPainel."+this.b}}
A.cU.prototype={}
A.aF.prototype={
af(){return"EstadoPedido."+this.b}}
A.ba.prototype={}
A.fN.prototype={
$2(a,b){var t,s=this.a,r=s.h(0,a)
if(r==null||r.length===0)t=b
else t=b.length===0||r===b?r:r+" \xb7 "+b
s.j(0,a,t)},
$S:48}
A.fL.prototype={
$1(a){return u.W.a(a).a===this.a.e},
$S:24}
A.fM.prototype={
$1(a){return J.bs(u.bn.a(a),new A.fK(this.a))},
$S:50}
A.fK.prototype={
$1(a){return u.W.a(a).a===this.a.e},
$S:24}
A.fV.prototype={
$1(a){var t=u.bC.a(a).x
return t===B.F||t===B.P},
$S:51}
A.fS.prototype={
$2(a,b){var t,s,r,q,p,o,n
A.q(a)
A.q(b)
try{q=u.N
p=u.X
t=u.f.a(B.j.am(b,null)).M(0,q,p)
o=B.j.aQ(A.G(["ok",A.kW(a,t)],q,p),null)
return o}catch(n){s=A.dd(n)
r=A.mf(n)
q=u.N
o=B.j.aQ(A.G(["erro",A.c(s),"pilha",A.c3(A.a(A.c(r).split("\n"),u.s),0,A.j_(6,"count",u.S),q).I(0,"\n")],q,q),null)
return o}},
$S:52}
A.eO.prototype={
$2(a,b){var t=u.r
return B.d.O(t.a(a).f,t.a(b).f)},
$S:53}
A.eP.prototype={
$2(a,b){var t=u.W
return B.d.O(t.a(a).y,t.a(b).y)},
$S:54}
A.eR.prototype={
$1(a){var t=this
return t.b.bm(a,t.c,t.e,t.d,t.a.a)},
$S:55}
A.eS.prototype={
$1(a){var t,s=a.c
if(s!==B.m&&s!==B.D)return!1
if(a.d.length===0)return!1
t=this.a.a.h(0,a.a)
s=!1
if(t!=null)if(!(typeof t=="string"&&t.length===0))s=!(u.j.b(t)&&J.ai(t))
if(s)return!1
return J.a0(this.b.$1(a))===0},
$S:5}
A.eQ.prototype={
$1(a){var t,s,r,q
u.gA.a(a)
t=A.a([],u.u)
for(s=J.z(A.m3(this.a.a,a)),r=u.N;s.k();){q=s.gn()
t.push(A.G(["nome",q.a,"hex",q.b],r,r))}return t},
$S:56};(function aliases(){var t=J.aV.prototype
t.bB=t.u})();(function installTearOffs(){var t=hunkHelpers._static_2,s=hunkHelpers._instance_1i,r=hunkHelpers.installInstanceTearOff,q=hunkHelpers._static_1
t(J,"ld","kc",14)
s(J.p.prototype,"gal","m",20)
var p
r(p=J.aH.prototype,"gaF",1,1,null,["$2","$1"],["b0","C"],13,0,0)
r(p,"gal",1,1,null,["$2","$1"],["bg","m"],13,0,0)
q(A,"lq","ls",1)
t(A,"lV","kf",14)
q(A,"m1","l_",58)
q(A,"lY","m5",39)
q(A,"m7","a4",20)
q(A,"mo","hC",4)})();(function inheritance(){var t=hunkHelpers.mixin,s=hunkHelpers.inherit,r=hunkHelpers.inheritMany
s(A.t,null)
r(A.t,[A.hl,J.cD,A.c0,J.b_,A.h,A.bL,A.aU,A.v,A.J,A.ek,A.K,A.b8,A.c6,A.be,A.aG,A.ac,A.bM,A.bh,A.aW,A.eo,A.e2,A.d6,A.dK,A.b5,A.a9,A.b4,A.aI,A.bD,A.bf,A.bC,A.d8,A.al,A.d2,A.ey,A.aQ,A.d5,A.bi,A.D,A.ca,A.cx,A.cz,A.eu,A.aD,A.d0,A.c1,A.er,A.bQ,A.u,A.bW,A.cS,A.bd,A.bY,A.ar,A.Z,A.m,A.dm,A.aa,A.R,A.cR,A.a7,A.a6,A.a8,A.dy,A.at,A.dP,A.az,A.a1,A.as,A.dW,A.ej,A.e9,A.bA,A.cU,A.ba])
r(J.cD,[J.cF,J.bS,J.bx,J.bv,J.aH])
r(J.bx,[J.aV,J.p])
r(J.aV,[J.e7,J.aO,J.bT])
s(J.cE,A.c0)
s(J.dF,J.p)
r(J.bv,[J.bR,J.cG])
r(A.h,[A.aX,A.x,A.b7,A.W,A.am,A.b3,A.bg,A.d_,A.d7,A.bF])
r(A.aX,[A.b0,A.cl])
s(A.c8,A.b0)
s(A.c7,A.cl)
r(A.aU,[A.cw,A.dj,A.cv,A.cX,A.dM,A.es,A.dq,A.dr,A.fr,A.fs,A.fU,A.f9,A.fa,A.fX,A.fY,A.fJ,A.h4,A.h2,A.h3,A.h1,A.ha,A.hb,A.fu,A.fm,A.fD,A.fF,A.fG,A.fI,A.eU,A.eV,A.eW,A.fv,A.fq,A.f5,A.f6,A.fw,A.eE,A.h6,A.h7,A.h0,A.eD,A.fd,A.e5,A.e6,A.e4,A.ei,A.fQ,A.fn,A.ds,A.dv,A.du,A.dt,A.dx,A.dw,A.dB,A.dD,A.eK,A.eF,A.eG,A.eH,A.eI,A.eJ,A.fi,A.fl,A.fg,A.fj,A.fk,A.f1,A.f2,A.fO,A.fx,A.fy,A.fc,A.fZ,A.fo,A.fp,A.dT,A.dU,A.dY,A.e0,A.dZ,A.e1,A.fB,A.eb,A.ec,A.ed,A.ee,A.ef,A.eg,A.eh,A.ea,A.em,A.hd,A.he,A.h8,A.h9,A.fL,A.fM,A.fK,A.fV,A.eR,A.eS,A.eQ])
r(A.cw,[A.eq,A.dk,A.dn,A.dG,A.dL,A.dN,A.ev,A.ft,A.eX,A.f8,A.eY,A.eT,A.fR,A.dE,A.dC,A.dz,A.dA,A.ff,A.fh,A.f0,A.dV,A.e_,A.dX,A.en,A.hc,A.fN,A.fS,A.eO,A.eP])
s(A.aB,A.c7)
r(A.v,[A.b1,A.aJ,A.d3])
r(A.J,[A.cJ,A.c4,A.cH,A.cY,A.cT,A.d1,A.bU,A.ct,A.aA,A.c5,A.bB,A.cy])
r(A.x,[A.M,A.b6,A.ak,A.a2,A.c9])
r(A.M,[A.c2,A.L,A.c_,A.d4])
s(A.bP,A.b7)
s(A.bO,A.b3)
r(A.ac,[A.bk,A.bl,A.bE])
r(A.bk,[A.d,A.cb])
r(A.bl,[A.cc,A.cd])
s(A.ce,A.bE)
s(A.H,A.bM)
r(A.aW,[A.bN,A.cf])
s(A.I,A.bN)
s(A.bX,A.c4)
r(A.cX,[A.cW,A.bt])
s(A.cg,A.d1)
s(A.aP,A.cf)
s(A.cI,A.bU)
s(A.dH,A.cx)
r(A.cz,[A.dJ,A.dI])
s(A.et,A.eu)
r(A.aA,[A.bZ,A.cC])
r(A.cv,[A.fE,A.fH,A.f7,A.fe,A.dR,A.dS,A.fC])
r(A.d0,[A.af,A.a_,A.aC,A.bV,A.bc,A.aF])
t(A.cl,A.D)})()
var v={G:typeof self!="undefined"?self:globalThis,typeUniverse:{eC:new Map(),tR:{},eT:{},tPV:{},sEA:[]},mangledGlobalNames:{l:"int",j4:"double",ah:"num",b:"String",r:"bool",bW:"Null",k:"List",t:"Object",A:"Map",bw:"JSObject"},mangledNames:{},types:["r(b)","b(au)","r(k<b>)","r(R)","b(b)","r(a7)","r(Z)","l(b)","b(ar)","l()","u<b,k<b>>(b,@)","l(b,b)","l(b?)","r(b9[l])","l(@,@)","~(t?,t?)","k<Z>()","b(R)","k<b>(t?)","l(l,Z)","r(t?)","b(aK)","r(aK)","r(u<b,k<b>>)","r(a1)","l(+(b,l),+(b,l))","b(@)","l(l,l)","k<R>(k<R>)","l(l,ar)","l(+(b,a6),+(b,a6))","A<b,k<a8>>(t?)","u<b,k<a8>>(b,@)","u<b,a6>(b,@)","r(b,t?)","r(a7?)","@(b)","r(a_)","~(t?)","r(b?)","l(+(l,at),+(l,at))","k<as>(k<@>)","A<b,k<b>>(t?)","u<b,+checklist,itens,opcionais,porItem,subitens(A<b,k<b>>,k<as>?,k<b>,A<b,k<b>>,k<b>)>(b,@)","b()","l(+(b,b),+(b,b))","l(l,b)","a_()","~(b,b)","r(@)","r(k<a1>)","r(ba)","b(b,b)","l(az,az)","l(a1,a1)","k<R>(a7)","k<A<b,b>>(k<a8>)","~(@,@)","@(@)","~(b,b,b{antigo:b})"],arrayRti:Symbol("$ti"),rttc:{"2;":(a,b)=>c=>c instanceof A.d&&a.b(c.a)&&b.b(c.b),"2;alteracoes,texto":(a,b)=>c=>c instanceof A.cb&&a.b(c.a)&&b.b(c.b),"3;":(a,b,c)=>d=>d instanceof A.cc&&a.b(d.a)&&b.b(d.b)&&c.b(d.c),"3;ambientes,itens,marcacoes":(a,b,c)=>d=>d instanceof A.cd&&a.b(d.a)&&b.b(d.b)&&c.b(d.c),"5;checklist,itens,opcionais,porItem,subitens":a=>b=>b instanceof A.ce&&A.mr(a,b.a)}}
A.kL(v.typeUniverse,JSON.parse('{"bT":"aV","e7":"aV","aO":"aV","cF":{"r":[],"aM":[]},"bS":{"aM":[]},"bx":{"bw":[]},"aV":{"bw":[]},"p":{"k":["1"],"x":["1"],"bw":[],"h":["1"]},"cE":{"c0":[]},"dF":{"p":["1"],"k":["1"],"x":["1"],"bw":[],"h":["1"]},"b_":{"y":["1"]},"bv":{"ah":[],"aq":["ah"]},"bR":{"l":[],"ah":[],"aq":["ah"],"aM":[]},"cG":{"ah":[],"aq":["ah"],"aM":[]},"aH":{"b":[],"aq":["b"],"b9":[],"aM":[]},"aX":{"h":["2"]},"bL":{"y":["2"]},"b0":{"aX":["1","2"],"h":["2"],"h.E":"2"},"c8":{"b0":["1","2"],"aX":["1","2"],"x":["2"],"h":["2"],"h.E":"2"},"c7":{"D":["2"],"k":["2"],"aX":["1","2"],"x":["2"],"h":["2"]},"aB":{"c7":["1","2"],"D":["2"],"k":["2"],"aX":["1","2"],"x":["2"],"h":["2"],"h.E":"2","D.E":"2"},"b1":{"v":["3","4"],"A":["3","4"],"v.K":"3","v.V":"4"},"cJ":{"J":[]},"x":{"h":["1"]},"M":{"x":["1"],"h":["1"]},"c2":{"M":["1"],"x":["1"],"h":["1"],"M.E":"1","h.E":"1"},"K":{"y":["1"]},"b7":{"h":["2"],"h.E":"2"},"bP":{"b7":["1","2"],"x":["2"],"h":["2"],"h.E":"2"},"b8":{"y":["2"]},"L":{"M":["2"],"x":["2"],"h":["2"],"M.E":"2","h.E":"2"},"W":{"h":["1"],"h.E":"1"},"c6":{"y":["1"]},"am":{"h":["1"],"h.E":"1"},"be":{"y":["1"]},"b3":{"h":["+(l,1)"],"h.E":"+(l,1)"},"bO":{"b3":["1"],"x":["+(l,1)"],"h":["+(l,1)"],"h.E":"+(l,1)"},"aG":{"y":["+(l,1)"]},"c_":{"M":["1"],"x":["1"],"h":["1"],"M.E":"1","h.E":"1"},"d":{"bk":[],"ac":[]},"cb":{"bk":[],"ac":[]},"cc":{"bl":[],"ac":[]},"cd":{"bl":[],"ac":[]},"ce":{"bE":[],"ac":[]},"bM":{"A":["1","2"]},"H":{"bM":["1","2"],"A":["1","2"]},"bg":{"h":["1"],"h.E":"1"},"bh":{"y":["1"]},"bN":{"aW":["1"],"bb":["1"],"x":["1"],"h":["1"]},"I":{"bN":["1"],"aW":["1"],"bb":["1"],"x":["1"],"h":["1"]},"bX":{"J":[]},"cH":{"J":[]},"cY":{"J":[]},"aU":{"b2":[]},"cv":{"b2":[]},"cw":{"b2":[]},"cX":{"b2":[]},"cW":{"b2":[]},"bt":{"b2":[]},"cT":{"J":[]},"aJ":{"v":["1","2"],"ic":["1","2"],"A":["1","2"],"v.K":"1","v.V":"2"},"b6":{"x":["1"],"h":["1"],"h.E":"1"},"b5":{"y":["1"]},"ak":{"x":["1"],"h":["1"],"h.E":"1"},"a9":{"y":["1"]},"a2":{"x":["u<1,2>"],"h":["u<1,2>"],"h.E":"u<1,2>"},"b4":{"y":["u<1,2>"]},"bk":{"ac":[]},"bl":{"ac":[]},"bE":{"ac":[]},"aI":{"bz":[],"b9":[]},"bD":{"aK":[],"au":[]},"d_":{"h":["aK"],"h.E":"aK"},"bf":{"y":["aK"]},"bC":{"au":[]},"d7":{"h":["au"],"h.E":"au"},"d8":{"y":["au"]},"d1":{"J":[]},"cg":{"J":[]},"aQ":{"y":["1"]},"bF":{"h":["1"],"h.E":"1"},"aP":{"aW":["1"],"id":["1"],"bb":["1"],"x":["1"],"h":["1"]},"bi":{"y":["1"]},"v":{"A":["1","2"]},"c9":{"x":["2"],"h":["2"],"h.E":"2"},"ca":{"y":["2"]},"aW":{"bb":["1"],"x":["1"],"h":["1"]},"cf":{"aW":["1"],"bb":["1"],"x":["1"],"h":["1"]},"d3":{"v":["b","@"],"A":["b","@"],"v.K":"b","v.V":"@"},"d4":{"M":["b"],"x":["b"],"h":["b"],"M.E":"b","h.E":"b"},"bU":{"J":[]},"cI":{"J":[]},"aD":{"aq":["aD"]},"l":{"ah":[],"aq":["ah"]},"k":{"x":["1"],"h":["1"]},"ah":{"aq":["ah"]},"bz":{"b9":[]},"aK":{"au":[]},"bb":{"x":["1"],"h":["1"]},"b":{"aq":["b"],"b9":[]},"d0":{"bu":[]},"ct":{"J":[]},"c4":{"J":[]},"aA":{"J":[]},"bZ":{"J":[]},"cC":{"J":[]},"c5":{"J":[]},"bB":{"J":[]},"cy":{"J":[]},"c1":{"J":[]},"cS":{"y":["l"]},"bd":{"kq":[]},"af":{"bu":[]},"a_":{"bu":[]},"aC":{"bu":[]},"bV":{"bu":[]},"aF":{"bu":[]},"bc":{"bu":[]}}'))
A.kK(v.typeUniverse,JSON.parse('{"cl":2,"cf":1,"cx":2,"cz":2}'))
var u=(function rtii(){var t=A.U
return{r:t("az"),C:t("a7"),U:t("aq<@>"),_:t("Z"),w:t("H<b,b>"),O:t("H<b,k<b>>"),M:t("I<b>"),dy:t("aD"),Q:t("x<@>"),bU:t("J"),cH:t("aF"),x:t("ar"),gY:t("a6"),Z:t("b2"),W:t("a1"),hf:t("h<@>"),dM:t("p<az>"),R:t("p<a7>"),m:t("p<Z>"),v:t("p<a8>"),V:t("p<ar>"),t:t("p<a1>"),k:t("p<as>"),bj:t("p<k<b>>"),J:t("p<A<b,t>>"),u:t("p<A<b,b>>"),d:t("p<A<b,t?>>"),gj:t("p<at>"),B:t("p<t>"),p:t("p<R>"),dc:t("p<bY>"),aD:t("p<ba>"),D:t("p<aa>"),c2:t("p<+(b,a6)>"),L:t("p<+(b,b)>"),aK:t("p<+(b,l)>"),bK:t("p<+(l,at)>"),db:t("p<+(bz,b,b)>"),bq:t("p<cR>"),az:t("p<bA>"),eq:t("p<cU>"),s:t("p<b>"),n:t("p<@>"),dC:t("p<l>"),bG:t("p<a7?>"),d4:t("p<b?>"),T:t("bS"),q:t("bw"),cj:t("bT"),eV:t("k<Z>"),gA:t("k<a8>"),bn:t("k<a1>"),dW:t("k<A<b,b>>"),ew:t("k<t>"),fX:t("k<R>"),a:t("k<b>"),j:t("k<@>"),dY:t("k<b?>"),gE:t("u<b,a6>"),eL:t("u<b,k<a8>>"),b:t("u<b,k<b>>"),aW:t("u<b,+checklist,itens,opcionais,porItem,subitens(A<b,k<b>>,k<as>?,k<b>,A<b,k<b>>,k<b>)>"),P:t("A<b,@>"),f:t("A<@,@>"),G:t("A<b,t?>"),e:t("L<b,b>"),c:t("bW"),K:t("t"),o:t("R"),E:t("b9"),bC:t("ba"),gT:t("mW"),bQ:t("+()"),eY:t("+(b,a6)"),fz:t("+(b,b)"),fr:t("+(b,l)"),l:t("+(l,at)"),cm:t("+checklist,itens,opcionais,porItem,subitens(A<b,k<b>>,k<as>?,k<b>,A<b,k<b>>,k<b>)"),F:t("aK"),N:t("b"),I:t("b(au)"),dG:t("b(b)"),ha:t("a_"),dm:t("aM"),ak:t("aO"),bc:t("W<Z>"),cc:t("W<b>"),eJ:t("am<b>"),y:t("r"),a0:t("r(Z)"),bB:t("r(b)"),i:t("j4"),z:t("@"),S:t("l"),gy:t("a7?"),eH:t("i3<bW>?"),an:t("bw?"),gh:t("k<ar>?"),g:t("k<@>?"),h:t("A<b,@>?"),Y:t("A<@,@>?"),X:t("t?"),dk:t("b?"),A:t("b(au)?"),br:t("d5?"),fQ:t("r?"),cD:t("j4?"),h6:t("l?"),cg:t("ah?"),H:t("ah"),cA:t("~(b,@)")}})();(function constants(){var t=hunkHelpers.makeConstList
B.aA=J.cD.prototype
B.b=J.p.prototype
B.d=J.bR.prototype
B.e=J.bv.prototype
B.a=J.aH.prototype
B.aB=J.bx.prototype
B.am=function getTagFallback(o) {
  var s = Object.prototype.toString.call(o);
  return s.substring(8, s.length - 1);
}
B.j=new A.dH()
B.E=new A.e9()
B.l=new A.ek()
B.F=new A.aF(0,"pendente")
B.P=new A.aF(1,"aberto")
B.Q=new A.af(0,"texto")
B.R=new A.af(1,"foto")
B.au=new A.af(2,"itens")
B.av=new A.af(3,"fotoDoTexto")
B.aw=new A.af(4,"textoDaFoto")
B.S=new A.af(5,"cantos")
B.ax=new A.af(6,"naoVerificado")
B.ay=new A.af(7,"alteracaoSemFoto")
B.G=new A.af(8,"coerencia")
B.c=t([],u.s)
B.cW=t([],u.R)
B.v={}
B.eF=new A.H(B.v,[],A.U("H<b,k<a8>>"))
B.az=new A.a6("generica","Item",null,null,null,B.c,B.c,B.cW,B.c,B.c,B.eF)
B.aC=new A.dI(null)
B.aD=new A.dJ(null)
B.aF=t(["genericas","generica","outra","outras","manual"],u.s)
B.aH=t(["madeira","MDF","metal","alum\xednio","PVC"],u.s)
B.U=t(["zero","um","dois","tr\xeas","quatro","cinco","seis","sete","oito","nove","dez"],u.s)
B.b4=t(["porta","gaveta","dobradi\xe7a","corredi\xe7a","trilho","puxador","fechadura","prateleira","nicho","cabideiro","maleiro","sapateira","espelho"],u.s)
B.H=t(["porta-ovos","gaveta de legumes","borracha de veda\xe7\xe3o","bandeja","prato girat\xf3rio","cesto","grelha","gaveta de sab\xe3o","prateleira de vidro","prateleira da porta"],u.s)
B.b6=t(["trancando e destrancando bem","emperrada","sem trancar","sem teste"],u.s)
B.io=new A.d("vidro","vidros?|espelhos?|blindex")
B.ic=new A.d("ventilador","ventilador(es)?|exaustor(es)?|ar[- ]condicionados?|coifas?")
B.hG=new A.d("chuveiro","chuveiros?|duchas?|aquecedor(es)?")
B.iY=new A.d("eletrico","tomadas?|interruptor(es)?|campainhas?|interfones?|disjuntor(es)?|fia[c\xe7][a\xe3]o")
B.hq=new A.d("lampada","l[a\xe2]mpadas?|lumin[a\xe1]rias?|plafons?|spots?|lustres?|arandelas?|refletor(es)?|pendentes?")
B.ib=new A.d("torneira","torneiras?|misturador(es)?|monocomando")
B.i6=new A.d("hidraulica","sif[a\xe3]o|sif[o\xf5]es|flex[i\xed]ve(l|is)|registros?|descargas?|v[a\xe1]lvulas?|caixa acoplada|engates?|canos?|encanamentos?")
B.j5=new A.d("louca","cubas?|tanques?|pias?|vasos?|lavat[o\xf3]rios?|bancadas?|granito|m[a\xe1]rmore|bacias?")
B.iX=new A.d("revestimento","pisos?|azulejos?|cer[a\xe2]micas?|porcelanatos?|pastilhas?|revestimentos?|rodap[e\xe9]s?|soleiras?|ladrilhos?|rejuntes?")
B.iE=new A.d("calcada","cal[c\xe7]adas?|cimentados?|contrapisos?|concreto|asfalto|paralelep[i\xed]pedos?")
B.jm=new A.d("pintado","paredes?|tetos?|forros?|muros?|fachadas?|reboco|massa corrida|pintura|gesso|alvenaria|laje")
B.b7=t([B.io,B.ic,B.hG,B.iY,B.hq,B.ib,B.i6,B.j5,B.iX,B.iE,B.jm],u.L)
B.be=t(["correndo bem no trilho","travando","saindo do trilho","sem teste"],u.s)
B.bj=t(["regular","ruim","p\xe9ssimo","pessimo","razo\xe1vel","mais ou menos"],u.s)
B.bm=t(["funcionando","sem pilhas","n\xe3o funciona","sem teste"],u.s)
B.bn=t(["funcionando nas tr\xeas velocidades","com barulho","balan\xe7ando","n\xe3o funciona","sem teste"],u.s)
B.bo=t(["acionando bem","descarga fraca","disparando","n\xe3o aciona","sem teste"],u.s)
B.Y=t(["interruptor","puxador","espelho","registro","ralo","sif\xe3o","trinco","spot","plafon","batente","assento","vidro"],u.s)
B.br=t(["infiltra[c\xe7](\xe3o|\xf5es|ao|oes)","umidade","goteiras?","vazamentos?\\s+(embutid[oa]s?|intern[oa]s?|n[oa]s?\\s+(parede|teto|forro|laje|tubula[c\xe7][a\xe3]o|alvenaria)|hidr[a\xe1]ulic[oa]s?)","recalques?","estrutura(l|is)","desplacamentos?","ferragens?\\s+expostas?","salitre","efloresc\xeancias?","telhas?\\s+(quebrad|desloc|solt|trincad|rachad)[a-z\xe0-\xfa]*","telhad[oa]s?\\s+(danificad|quebrad|com\\s+(goteira|infiltra|vazamento|falha))[a-z\xe0-\xfa]*","lajes?\\s+(trincad|rachad|com\\s+(trinca|rachadura|fissura|infiltra|goteira|umidade))[a-z\xe0-\xfa]*","(pisos?|porcelanatos?|cer[a\xe2]micas?|lajotas?|revestimentos?|azulejos?)\\s+(oc[oa]s?|solt[oa]s?|descolad[oa]s?|estufad[oa]s?|levantad[oa]s?)","som\\s+(cavo|oco)","oc[oa]s?\\s+ao\\s+(toque|bater|pisar)"],u.s)
B.dq=t(["lavabo","toalete","toilette"],u.s)
B.hT=new A.d("Lavabo",B.dq)
B.aN=t(["banheiro","wc","sanitario","banho","lavabo"],u.s)
B.hk=new A.d("Banheiro",B.aN)
B.c4=t(["cozinha","copa","kitchenette","kitnet","quitinete"],u.s)
B.hV=new A.d("Cozinha",B.c4)
B.cL=t(["copa"],u.s)
B.ht=new A.d("Copa",B.cL)
B.e0=t(["servico","tanque","lavanderia"],u.s)
B.iK=new A.d("\xc1rea de servi\xe7o",B.e0)
B.dr=t(["lavanderia"],u.s)
B.hN=new A.d("Lavanderia",B.dr)
B.e1=t(["suite"],u.s)
B.jl=new A.d("Su\xedte",B.e1)
B.bw=t(["dormitorio","quarto","dorm","estudio","hospedes"],u.s)
B.i5=new A.d("Dormit\xf3rio",B.bw)
B.aR=t(["escritorio","office","biblioteca","estudo"],u.s)
B.hE=new A.d("Escrit\xf3rio",B.aR)
B.el=t(["sala","living","estar","tv","home","jantar"],u.s)
B.jj=new A.d("Sala",B.el)
B.d0=t(["gourmet","churrasqueira","churrasco","espaco gourmet"],u.s)
B.hA=new A.d("\xc1rea gourmet",B.d0)
B.ej=t(["varanda","alpendre","balcao"],u.s)
B.iF=new A.d("Varanda",B.ej)
B.e_=t(["sacada"],u.s)
B.hY=new A.d("Sacada",B.e_)
B.e7=t(["terraco","cobertura"],u.s)
B.hD=new A.d("Terra\xe7o",B.e7)
B.d3=t(["garagem","vaga","abrigo","estacionamento"],u.s)
B.h9=new A.d("Garagem",B.d3)
B.cM=t(["corredor","circulacao","passagem"],u.s)
B.ir=new A.d("Corredor",B.cM)
B.da=t(["hall","entrada","vestibulo"],u.s)
B.iG=new A.d("Hall",B.da)
B.dR=t(["deposito","quartinho","dispensa","despensa"],u.s)
B.hP=new A.d("Dep\xf3sito",B.dR)
B.dQ=t(["quintal","fundos","externa"],u.s)
B.iS=new A.d("Quintal",B.dQ)
B.di=t(["jardim","gramado"],u.s)
B.hI=new A.d("Jardim",B.di)
B.cY=t(["escada","escadaria"],u.s)
B.hy=new A.d("Escadaria",B.cY)
B.d1=t(["fachada","frente"],u.s)
B.hC=new A.d("Fachada",B.d1)
B.bv=t([B.hT,B.hk,B.hV,B.ht,B.iK,B.hN,B.jl,B.i5,B.hE,B.jj,B.hA,B.iF,B.hY,B.hD,B.h9,B.ir,B.iG,B.hP,B.iS,B.hI,B.hy,B.hC],A.U("p<+(b,k<b>)>"))
B.bx=t(["MDF","MDP","madeira maci\xe7a","laca","f\xf3rmica","a\xe7o","PVC"],u.s)
B.bA=t(["trincas?","trincad[oa]s?","rachaduras?","rachad[oa]s?","fissuras?","fissurad[oa]s?"],u.s)
B.ie=new A.d("","Sem garantia / n\xe3o informada")
B.iD=new A.d("fianca","Seguro fian\xe7a")
B.i_=new A.d("titulo","T\xedtulo de capitaliza\xe7\xe3o")
B.it=new A.d("credaluga","Credaluga")
B.iR=new A.d("loft","Loft")
B.iu=new A.d("credpago","CredPago")
B.iC=new A.d("garantidora","Garantidora")
B.ip=new A.d("caucao","Cau\xe7\xe3o")
B.iz=new A.d("fiador","Fiador")
B.bJ=t([B.ie,B.iD,B.i_,B.it,B.iR,B.iu,B.iC,B.ip,B.iz],u.L)
B.bL=t(["lumin\xe1ria","luminaria","spot","plafon","plafom","lustre","pendente","arandela","ventilador de teto","refletor","balizador","abajur","luz de","calha de luz","trilho eletrificado","painel de led","globo"],u.s)
B.h=t(["funcionando","n\xe3o funciona","sem teste"],u.s)
B.bX=t(["gelando","n\xe3o gela","sem teste"],u.s)
B.hc=new A.d("resist[e\xea]ncia (queimada|queimou)","Trocar a resist\xeancia")
B.hp=new A.d("sem pilhas?","Colocar pilhas no controle remoto")
B.i4=new A.d("controle.{0,20}(n[a\xe3]o funciona|quebrado|faltando)|sem controle","Fazer substitui\xe7\xe3o do controle remoto")
B.ia=new A.d("calc[a\xe1]rio|limo|\blodo\b","Fazer faxina")
B.h8=new A.d("rejunte (faltando|falhado|com falhas)|falta de rejunte|sem rejunte","Fazer reparo no rejunte")
B.hx=new A.d("entupid[oa]s?|obstru[i\xed]d[oa]","Fazer desentupimento")
B.iI=new A.d("cupim|cupins","Fazer descupiniza\xe7\xe3o e reparo")
B.jo=new A.d("ferrugem|enferrujad|oxida[c\xe7][a\xe3]o|oxidad","Fazer reparo (tratar a ferrugem) e pintura")
B.iZ=new A.d("marcas? de queimad|\bqueimado\b(?!.*l[a\xe2]mpada)","Fazer reparo")
B.iw=new A.d("tampa das pilhas","Fazer substitui\xe7\xe3o da tampa")
B.c8=t([B.hc,B.hp,B.i4,B.ia,B.h8,B.hx,B.iI,B.jo,B.iZ,B.iw],u.L)
B.ca=t(["correndo bem nos trilhos","enroscando","saindo do trilho","com dificuldade de uso"],u.s)
B.cb=t(["abrindo a fechadura","n\xe3o abre","sem teste"],u.s)
B.y=t(["tomada","ma\xe7aneta","fechadura","dobradi\xe7a","torneira","porta","gaveta","lumin\xe1ria","tampa","tela","grade"],u.s)
B.hZ=new A.d("pintura usada","pintura em bom estado")
B.hj=new A.d("em (perfeito|\xf3timo|otimo|excelente) estado( de uso)?( e (de )?funcionamento)?","em bom estado")
B.j0=new A.d("em ordem","em bom estado")
B.ha=new A.d("(?<!n\xe3o )(?<!n\xe3o est\xe1 )(est\xe1 )?ok","em bom estado")
B.i0=new A.d("funcionando (perfeitamente|bem|normalmente|corretamente)( suas fun\xe7\xf5es)?","funcionando")
B.jc=new A.d("n\xe3o h\xe1 vazamento","sem vazamento")
B.i8=new A.d("na cor (branc|pret|amarel|vermelh)o(?! (gelo|neve))","na cor $1a")
B.il=new A.d("eletroest[a\xe1]tic([oa])","eletrost\xe1tic$1")
B.iU=new A.d("machas","manchas")
B.hl=new A.d("led(s?)","LED$1")
B.iV=new A.d("mdf","MDF")
B.iW=new A.d("mdp","MDP")
B.j4=new A.d("pvc","PVC")
B.hb=new A.d("n\xe3o funcionando","n\xe3o funciona")
B.j7=new A.d("(sem testar|n\xe3o testad[oa])","sem teste")
B.jg=new A.d("lugad([oa])","ligad$1")
B.iQ=new A.d("levez","leves")
B.jd=new A.d("fazer limpeza","fazer faxina")
B.hU=new A.d("nao","n\xe3o")
B.iq=new A.d("tambem","tamb\xe9m")
B.j1=new A.d("agua","\xe1gua")
B.hs=new A.d("eletric([oa]s?)","el\xe9tric$1")
B.j6=new A.d("ceramica","cer\xe2mica")
B.hv=new A.d("aluminio","alum\xednio")
B.hJ=new A.d("lampada(s?)","l\xe2mpada$1")
B.im=new A.d("luminaria(s?)","lumin\xe1ria$1")
B.hf=new A.d("marmore","m\xe1rmore")
B.hw=new A.d("macaneta(s?)","ma\xe7aneta$1")
B.ik=new A.d("sanitario","sanit\xe1rio")
B.i9=new A.d("armario(s?)","arm\xe1rio$1")
B.iA=new A.d("rodape(s?)","rodap\xe9$1")
B.i3=new A.d("latex","l\xe1tex")
B.hW=new A.d("acrilic([oa])","acr\xedlic$1")
B.is=new A.d("eletrostatica","eletrost\xe1tica")
B.hd=new A.d("plastic([oa]s?)","pl\xe1stic$1")
B.hg=new A.d("infiltracao","infiltra\xe7\xe3o")
B.jf=new A.d("vazamento(s?)","vazamento$1")
B.j3=new A.d("porcelanto","porcelanato")
B.hR=new A.d("tomda(s?)","tomada$1")
B.ix=new A.d("interru?o?tor(es)?","interruptor$1")
B.iN=new A.d("disjuntor(es)?","disjuntor$1")
B.hr=new A.d("otimo","em bom estado")
B.cd=t([B.hZ,B.hj,B.j0,B.ha,B.i0,B.jc,B.i8,B.il,B.iU,B.hl,B.iV,B.iW,B.j4,B.hb,B.j7,B.jg,B.iQ,B.jd,B.hU,B.iq,B.j1,B.hs,B.j6,B.hv,B.hJ,B.im,B.hf,B.hw,B.ik,B.i9,B.iA,B.i3,B.hW,B.is,B.hd,B.hg,B.jf,B.j3,B.hR,B.ix,B.iN,B.hr],u.L)
B.ap=new A.aC("Dano \xb7 cobrar","Lei 8.245/91, art. 23, III",0,"dano")
B.aq=new A.aC("Desgaste natural \xb7 n\xe3o cobr\xe1vel do locat\xe1rio","Lei 8.245/91, art. 23, III",1,"desgaste")
B.ar=new A.aC("Altera\xe7\xe3o do locat\xe1rio \xb7 verificar","Lei 8.245/91, art. 23, VI; art. 36",2,"alteracao")
B.ao=new A.aC("A cargo do locador \xb7 estrutura","Lei 8.245/91, art. 22, I e IV",3,"manutencao")
B.an=new A.aC("Faxina","Lei 8.245/91, art. 23, III",4,"faxina")
B.cm=t([B.ap,B.aq,B.ar,B.ao,B.an],A.U("p<aC>"))
B.as=new A.aF(2,"enviado")
B.at=new A.aF(3,"feito")
B.co=t([B.F,B.P,B.as,B.at],A.U("p<aF>"))
B.cs=t(["LED","incandescente","fluorescente compacta","fluorescente tubular","dicroica","sem l\xe2mpada"],u.s)
B.ct=t(["acendendo","n\xe3o acende","piscando","sem teste"],u.s)
B.cu=t(["aparelho","tipo"],u.s)
B.a1=t(["M\xf3veis e planejados","Fechaduras e ferragens"],u.s)
B.cz=t(["pl\xe1stico","acr\xedlico","lou\xe7a","metal","alum\xednio","inox","cromado","vidro","madeira","MDF","gesso","cer\xe2mica","granito","PVC"],u.s)
B.cA=t(["abrindo e fechando, sem vazamento","vazando","pingando","emperrado","sem teste"],u.s)
B.a2=t([],u.v)
B.cU=t([],u.V)
B.n=t([],u.t)
B.cV=t([],u.k)
B.f=t([],u.n)
B.I=t([],u.d4)
B.cX=t([],u.db)
B.d5=t(["ralos?\\s+entupid[oa]s?","rejuntes?\\s+(sem\\s+manuten|deteriorad|faltando|com\\s+falha|danificad)[a-z\xe0-\xfa]*","(falta|aus[e\xea]ncia)\\s+de\\s+(limpeza|manuten[c\xe7][a\xe3]o|rejunte|silicone|veda[c\xe7][a\xe3]o)","calhas?\\s+(sujas?|entupid[oa]s?|sem\\s+limpeza)","batid[ao]s?","impactos?","mau\\s+uso","(causad|provocad|quebrad|danificad)[oa]s?\\s+pel[oa]\\s+(uso\\s+indevido|locat[a\xe1]ri|inquilin|morador)[a-z\xe0-\xfa]*","(furos?|furad[oa]s?)\\s+(de|para)\\s+(bucha|prego|parafuso|quadro|suporte)"],u.s)
B.d8=t(["funcionando","n\xe3o funciona","danificado","sem teste"],u.s)
B.bO=t(["pl\xe1stico","vidro","inox","aramado","borracha"],u.s)
B.ft=new A.m("Tipo",B.c,B.bO,B.c,!1,!1,"",B.c)
B.ja=new A.d(B.H,B.ft)
B.bl=t(["toalha","roup\xe3o","len\xe7ol","fronha","edredom","cobertor","manta","colcha","travesseiro","protetor de colch\xe3o","saia de cama","jogo de cama","capa de almofada","pano de prato","guardanapo","jogo americano","tapete de banheiro","cortina de tecido"],u.s)
B.du=t(["algod\xe3o","percal","microfibra","malha","poli\xe9ster","linho","felpudo","plush"],u.s)
B.a6=t(["Cama, mesa e banho"],u.s)
B.ab=new A.m("Tipo",B.c,B.du,B.a6,!1,!1,"",B.c)
B.ij=new A.d(B.bl,B.ab)
B.aS=t(["garfo","faca","colher","concha","escumadeira","esp\xe1tula","pegador","abridor de latas","saca-rolhas","ralador","peneira","porta-talheres","talher"],u.s)
B.cP=t(["inox","prata","pl\xe1stico","madeira","silicone"],u.s)
B.a7=t(["Utens\xedlios e lou\xe7as de mesa"],u.s)
B.ae=new A.m("Tipo",B.c,B.cP,B.a7,!1,!1,"",B.c)
B.hh=new A.d(B.aS,B.ae)
B.bk=t(["prato","pires","tigela","copo","ta\xe7a","x\xedcara","caneca","jarra","travessa","saladeira","a\xe7ucareiro","pote","fruteira"],u.s)
B.aJ=t(["porcelana","vidro","cer\xe2mica","cristal","lou\xe7a","pl\xe1stico","melamina","inox"],u.s)
B.af=new A.m("Tipo",B.c,B.aJ,B.a7,!1,!1,"",B.c)
B.id=new A.d(B.bk,B.af)
B.bz=t(["panela","frigideira","leiteira","chaleira","forma","assadeira","garrafa t\xe9rmica"],u.s)
B.dz=t(["inox","alum\xednio","antiaderente","ferro fundido","cer\xe2mica","vidro"],u.s)
B.a_=t(["Utens\xedlios e lou\xe7as de mesa","Eletroport\xe1teis e cozinha"],u.s)
B.ac=new A.m("Tipo",B.c,B.dz,B.a_,!1,!1,"",B.c)
B.iv=new A.d(B.bz,B.ac)
B.bS=t(["t\xe1bua de corte","escorredor de lou\xe7a","escorredor de macarr\xe3o","balde","vassoura","rodo","p\xe1 de lixo"],u.s)
B.cc=t(["pl\xe1stico","madeira","inox","bambu","vidro"],u.s)
B.fq=new A.m("Tipo",B.c,B.cc,B.c,!1,!1,"",B.c)
B.j_=new A.d(B.bS,B.fq)
B.er=t(["espelho de tomada","espelho de interruptor"],u.s)
B.cw=t(["4x2","4x4","cego"],u.s)
B.ez=t(["pl\xe1stico","metal","vidro"],u.s)
B.z=t(["El\xe9trica e ilumina\xe7\xe3o t\xe9cnica"],u.s)
B.fv=new A.m("Tipo",B.cw,B.ez,B.z,!0,!1,"",B.c)
B.iJ=new A.d(B.er,B.fv)
B.ek=t(["vidro"],u.s)
B.b8=t(["incolor","liso","fosco","jateado","canelado","mini boreal","fum\xea","bronze","verde","espelhado","temperado","laminado","aramado","com pel\xedcula"],u.s)
B.i=t(["Portas, janelas e vidros"],u.s)
B.fe=new A.m("Tipo de vidro",B.b8,B.c,B.i,!1,!1,"",B.c)
B.iL=new A.d(B.ek,B.fe)
B.cZ=t(["espelho","espelheira"],u.s)
B.d6=t(["bisotado","lapidado","com moldura","sem moldura","com ilumina\xe7\xe3o","com arm\xe1rio"],u.s)
B.fF=new A.m("Tipo",B.d6,B.c,B.c,!1,!1,"",B.c)
B.hH=new A.d(B.cZ,B.fF)
B.d2=t(["fechadura"],u.s)
B.aO=t(["de cilindro","tetra","digital","eletr\xf4nica","de sobrepor","tipo bico de papagaio","tipo tranqueta","com trava auxiliar"],u.s)
B.a3=t(["metal","inox","lat\xe3o","cromado","alum\xednio"],u.s)
B.o=t(["Fechaduras e ferragens"],u.s)
B.fm=new A.m("Tipo",B.aO,B.a3,B.o,!0,!0,"",B.c)
B.hB=new A.d(B.d2,B.fm)
B.c0=t(["ma\xe7aneta","macaneta"],u.s)
B.b5=t(["tipo alavanca","tipo bola","com roseta","com espelho"],u.s)
B.h_=new A.m("Tipo",B.b5,B.a3,B.o,!0,!0,"",B.c)
B.hX=new A.d(B.c0,B.h_)
B.ee=t(["trinco","tranca","ferrolho","fecho"],u.s)
B.cj=t(["de embutir","de sobrepor","tipo fecho concha","tipo cremona"],u.s)
B.cC=t(["metal","inox","alum\xednio","lat\xe3o"],u.s)
B.fB=new A.m("Tipo",B.cj,B.cC,B.o,!0,!0,"",B.c)
B.ji=new A.d(B.ee,B.fB)
B.ec=t(["torneira","misturador"],u.s)
B.bh=t(["de mesa","de parede","monocomando","com misturador","gourmet","com arejador","de jardim","el\xe9trica","com sensor","de bica alta"],u.s)
B.x=t(["metal cromado","inox","lat\xe3o","alum\xednio","pl\xe1stico"],u.s)
B.k=t(["Torneiras e metais sanit\xe1rios"],u.s)
B.fy=new A.m("Tipo",B.bh,B.x,B.k,!0,!0,"",B.c)
B.je=new A.d(B.ec,B.fy)
B.dW=t(["registro"],u.s)
B.c2=t(["de gaveta","de press\xe3o","monocomando","de esfera"],u.s)
B.fY=new A.m("Tipo",B.c2,B.x,B.k,!0,!0,"",B.c)
B.hO=new A.d(B.dW,B.fY)
B.b9=t(["ducha higi\xeanica","ducha higienica"],u.s)
B.bs=t(["com registro","com gatilho","com mangueira flex\xedvel"],u.s)
B.ew=t(["metal cromado","pl\xe1stico","inox"],u.s)
B.fd=new A.m("Tipo",B.bs,B.ew,B.k,!0,!0,"",B.c)
B.ho=new A.d(B.b9,B.fd)
B.cI=t(["chuveiro","ducha"],u.s)
B.bQ=t(["el\xe9trico","a g\xe1s","de teto","de parede","com desviador"],u.s)
B.bd=t(["pl\xe1stico","metal cromado","inox"],u.s)
B.A=t(["Chuveiros e aquecedores"],u.s)
B.fC=new A.m("Tipo",B.bQ,B.bd,B.A,!0,!0,"",B.c)
B.hQ=new A.d(B.cI,B.fC)
B.et=t(["sif\xe3o","sifao"],u.s)
B.ci=t(["sanfonado","r\xedgido","de copo","flex\xedvel","extens\xedvel"],u.s)
B.c3=t(["PVC","metal cromado","inox","pl\xe1stico"],u.s)
B.b0=t(["Tubos e conex\xf5es","Torneiras e metais sanit\xe1rios"],u.s)
B.ff=new A.m("Tipo",B.ci,B.c3,B.b0,!1,!0,"",B.c)
B.iy=new A.d(B.et,B.ff)
B.aT=t(["flex\xedvel","flexivel","engate"],u.s)
B.cf=t(["tran\xe7ado","de PVC","cromado"],u.s)
B.fJ=new A.m("Tipo",B.cf,B.c,B.k,!1,!0,"",B.c)
B.hz=new A.d(B.aT,B.fJ)
B.bE=t(["v\xe1lvula","valvula","acionamento","caixa acoplada"],u.s)
B.aG=t(["de descarga (Hydra)","de escoamento","click","americana","de pia","de duplo acionamento"],u.s)
B.fr=new A.m("Tipo",B.aG,B.x,B.k,!0,!0,"",B.c)
B.ig=new A.d(B.bE,B.fr)
B.cv=t(["assento"],u.s)
B.dA=t(["comum","almofadado","com fechamento lento","de encaixe","infantil"],u.s)
B.ea=t(["pl\xe1stico","polipropileno","MDF","resina","madeira"],u.s)
B.p=t(["Lou\xe7as e cubas"],u.s)
B.fO=new A.m("Tipo",B.dA,B.ea,B.p,!0,!1,"",B.c)
B.iT=new A.d(B.cv,B.fO)
B.cF=t(["cuba","pia","lavat\xf3rio","lavatorio"],u.s)
B.bI=t(["de embutir","de sobrepor","de semiencaixe","de apoio","esculpida","dupla"],u.s)
B.c5=t(["lou\xe7a","inox","granito","m\xe1rmore","vidro","resina","porcelanato"],u.s)
B.fs=new A.m("Tipo",B.bI,B.c5,B.p,!0,!1,"",B.c)
B.jb=new A.d(B.cF,B.fs)
B.dY=t(["vaso","bacia","bid\xea","bide","mict\xf3rio"],u.s)
B.dG=t(["com caixa acoplada","convencional","suspenso","com v\xe1lvula"],u.s)
B.bu=t(["lou\xe7a"],u.s)
B.h6=new A.m("Tipo",B.dG,B.bu,B.p,!0,!0,"",B.c)
B.i1=new A.d(B.dY,B.h6)
B.e5=t(["tanque"],u.s)
B.bY=t(["simples","duplo","com coluna","suspenso"],u.s)
B.dp=t(["lou\xe7a","inox","pl\xe1stico","granito","m\xe1rmore sint\xe9tico"],u.s)
B.fE=new A.m("Tipo",B.bY,B.dp,B.p,!0,!1,"",B.c)
B.hu=new A.d(B.e5,B.fE)
B.dN=t(["puxador"],u.s)
B.dO=t(["tipo al\xe7a","tipo concha","tipo bot\xe3o","de perfil","cava","tipo ponto"],u.s)
B.dC=t(["inox","alum\xednio","metal","cromado","madeira","pl\xe1stico","lat\xe3o"],u.s)
B.J=t(["Fechaduras e ferragens","M\xf3veis e planejados"],u.s)
B.fS=new A.m("Tipo",B.dO,B.dC,B.J,!0,!1,"",B.c)
B.j9=new A.d(B.dN,B.fS)
B.df=t(["dobradi\xe7a","dobradica"],u.s)
B.dS=t(["comum","com amortecedor","de press\xe3o","invis\xedvel"],u.s)
B.c9=t(["metal","inox","lat\xe3o"],u.s)
B.h1=new A.m("Tipo",B.dS,B.c9,B.o,!0,!0,"",B.c)
B.ih=new A.d(B.df,B.h1)
B.cO=t(["corredi\xe7a","corredica"],u.s)
B.aV=t(["telesc\xf3pica","oculta","com amortecedor","comum"],u.s)
B.dy=t(["metal","nylon"],u.s)
B.fn=new A.m("Tipo",B.aV,B.dy,B.o,!0,!0,"",B.c)
B.jk=new A.d(B.cO,B.fn)
B.eb=t(["tomada"],u.s)
B.e9=t(["simples","dupla","tripla","com USB","de TV","de rede","de telefone","de piso"],u.s)
B.W=t(["pl\xe1stico","vidro","metal"],u.s)
B.bB=t(["10 A","20 A","no padr\xe3o antigo","universal"],u.s)
B.h7=new A.m("Tipo",B.e9,B.W,B.z,!0,!0,"Padr\xe3o / amperagem",B.bB)
B.jn=new A.d(B.eb,B.h7)
B.de=t(["interruptor"],u.s)
B.bK=t(["simples","paralelo","intermedi\xe1rio","dimmer","touch","com tomada","com campainha","com sensor de presen\xe7a"],u.s)
B.dH=t(["de uma tecla","de duas teclas","de tr\xeas teclas","de quatro teclas"],u.s)
B.h2=new A.m("Tipo",B.bK,B.W,B.z,!0,!0,"Teclas",B.dH)
B.hS=new A.d(B.de,B.h2)
B.dc=t(["porta-toalha","porta toalha","toalheiro"],u.s)
B.cN=t(["de barra","de argola","de gancho","aquecido","de bancada"],u.s)
B.fh=new A.m("Tipo",B.cN,B.x,B.k,!0,!1,"",B.c)
B.hF=new A.d(B.dc,B.fh)
B.bV=t(["porta-papel","porta papel","papeleira"],u.s)
B.b_=t(["de parede","com tampa","de rolo","de ch\xe3o"],u.s)
B.d_=t(["metal cromado","inox","lat\xe3o","alum\xednio","pl\xe1stico","lou\xe7a"],u.s)
B.fU=new A.m("Tipo",B.b_,B.d_,B.k,!0,!1,"",B.c)
B.iB=new A.d(B.bV,B.fU)
B.c_=t(["saboneteira","porta-shampoo","porta shampoo","cabide","gancho","porta-escova","cesto","barra de apoio"],u.s)
B.bT=t(["de parede","de canto","de embutir","de ventosa"],u.s)
B.ch=t(["metal cromado","inox","lat\xe3o","alum\xednio","pl\xe1stico","lou\xe7a","vidro"],u.s)
B.fZ=new A.m("Tipo",B.bT,B.ch,B.k,!0,!1,"",B.c)
B.hK=new A.d(B.c_,B.fZ)
B.dV=t(["ralo"],u.s)
B.bN=t(["comum","linear","oculto","sifonado","seco","com grelha de inox","abre e fecha"],u.s)
B.aZ=t(["PVC","inox","metal cromado","alum\xednio"],u.s)
B.X=t(["Tubos e conex\xf5es"],u.s)
B.fW=new A.m("Tipo",B.bN,B.aZ,B.X,!1,!0,"",B.c)
B.hL=new A.d(B.dV,B.fW)
B.e6=t(["tela"],u.s)
B.c6=t(["mosquiteira","de prote\xe7\xe3o","retr\xe1til","fixa"],u.s)
B.aY=t(["nylon","fibra de vidro","alum\xednio","metal"],u.s)
B.fg=new A.m("Tipo",B.c6,B.aY,B.c,!0,!1,"",B.c)
B.hm=new A.d(B.e6,B.fg)
B.d7=t(["grade"],u.s)
B.eo=t(["fixa","de abrir","de correr"],u.s)
B.aU=t(["ferro","alum\xednio","metal"],u.s)
B.fK=new A.m("Tipo",B.eo,B.aU,B.c,!0,!1,"",B.c)
B.j2=new A.d(B.d7,B.fK)
B.ed=t(["trilho","roldana"],u.s)
B.cB=t(["alum\xednio","nylon","metal","inox"],u.s)
B.fL=new A.m("Tipo",B.c,B.cB,B.c,!0,!0,"",B.c)
B.hM=new A.d(B.ed,B.fL)
B.dJ=t(["persiana","cortina"],u.s)
B.c1=t(["horizontal","vertical","rol\xf4","romana","double vision","blackout"],u.s)
B.dm=t(["tecido","PVC","alum\xednio","madeira","bambu"],u.s)
B.V=t(["Cortinas e persianas"],u.s)
B.h4=new A.m("Tipo",B.c1,B.dm,B.V,!0,!0,"",B.c)
B.iM=new A.d(B.dJ,B.h4)
B.bf=t(["l\xe2mpada","lampada"],u.s)
B.dE=t(["LED","incandescente","fluorescente compacta","fluorescente tubular","dicroica","hal\xf3gena"],u.s)
B.a5=t(["Ilumina\xe7\xe3o e l\xe2mpadas"],u.s)
B.fp=new A.m("Tipo",B.dE,B.c,B.a5,!1,!0,"",B.c)
B.i7=new A.d(B.bf,B.fp)
B.cG=t(["campainha","interfone","porteiro"],u.s)
B.dk=t(["com fio","sem fio","com v\xeddeo"],u.s)
B.bF=t(["pl\xe1stico"],u.s)
B.K=t(["Seguran\xe7a e comunica\xe7\xe3o"],u.s)
B.fo=new A.m("Tipo",B.dk,B.bF,B.K,!0,!0,"",B.c)
B.iH=new A.d(B.cG,B.fo)
B.aI=t(["quadro de disjuntores","quadro de luz","disjuntor"],u.s)
B.dL=t(["de embutir","de sobrepor"],u.s)
B.cq=t(["metal","pl\xe1stico"],u.s)
B.fl=new A.m("Tipo",B.dL,B.cq,B.z,!0,!0,"",B.c)
B.he=new A.d(B.aI,B.fl)
B.cK=t(["controle"],u.s)
B.eq=t(["do ar-condicionado","da TV","do port\xe3o","do ventilador","universal"],u.s)
B.dX=t(["Ar-condicionado e ventila\xe7\xe3o","TVs e eletr\xf4nicos","Seguran\xe7a e comunica\xe7\xe3o"],u.s)
B.fN=new A.m("Tipo",B.eq,B.c,B.dX,!1,!0,"",B.c)
B.i2=new A.d(B.cK,B.fN)
B.d4=t(["gaveta"],u.s)
B.cg=t(["comum","com corredi\xe7a telesc\xf3pica","com amortecedor","interna","basculante"],u.s)
B.B=t(["MDF","MDP","madeira maci\xe7a","laca","f\xf3rmica","vidro","espelho","alum\xednio"],u.s)
B.fT=new A.m("Tipo",B.cg,B.B,B.J,!0,!0,"",B.c)
B.iO=new A.d(B.d4,B.fT)
B.dM=t(["prateleira"],u.s)
B.aQ=t(["fixa","regul\xe1vel","de vidro","aramada"],u.s)
B.h3=new A.m("Tipo",B.aQ,B.B,B.c,!0,!1,"",B.c)
B.iP=new A.d(B.dM,B.h3)
B.cE=t(["cabideiro"],u.s)
B.dv=t(["tubo oval","tubo redondo","basculante"],u.s)
B.dn=t(["alum\xednio","a\xe7o cromado","inox","madeira"],u.s)
B.fk=new A.m("Tipo",B.dv,B.dn,B.c,!0,!1,"",B.c)
B.jh=new A.d(B.cE,B.fk)
B.dF=t(["nicho"],u.s)
B.cl=t(["aberto","com ilumina\xe7\xe3o","de canto"],u.s)
B.fA=new A.m("Tipo",B.cl,B.B,B.c,!0,!1,"",B.c)
B.ii=new A.d(B.dF,B.fA)
B.dx=t(["maleiro","sapateira"],u.s)
B.dZ=t(["com porta","aberto","basculante"],u.s)
B.fP=new A.m("Tipo",B.dZ,B.B,B.c,!0,!1,"",B.c)
B.hn=new A.d(B.dx,B.fP)
B.ba=t(["porta de arm\xe1rio","porta do arm\xe1rio","porta"],u.s)
B.dw=t(["de giro","de correr","basculante","de abrir para cima"],u.s)
B.bP=t(["MDF","MDP","madeira maci\xe7a","laca","f\xf3rmica","vidro","espelho","alum\xednio","madeira","a\xe7o","alum\xednio"],u.s)
B.fQ=new A.m("Abertura",B.dw,B.bP,B.J,!0,!0,"",B.c)
B.j8=new A.d(B.ba,B.fQ)
B.cH=t(["chave"],u.s)
B.dt=t(["tetra","simples","de cilindro","tag","cart\xe3o","controle de port\xe3o"],u.s)
B.fu=new A.m("Tipo",B.dt,B.c,B.o,!1,!0,"",B.c)
B.hi=new A.d(B.cH,B.fu)
B.a4=t([B.ja,B.ij,B.hh,B.id,B.iv,B.j_,B.iJ,B.iL,B.hH,B.hB,B.hX,B.ji,B.je,B.hO,B.ho,B.hQ,B.iy,B.hz,B.ig,B.iT,B.jb,B.i1,B.hu,B.j9,B.ih,B.jk,B.jn,B.hS,B.hF,B.iB,B.hK,B.hL,B.hm,B.j2,B.hM,B.iM,B.i7,B.iH,B.he,B.i2,B.iO,B.iP,B.jh,B.ii,B.hn,B.j8,B.hi],A.U("p<+(k<b>,m)>"))
B.dh=t(["abrindo e fechando bem","arrastando","desalinhada","com dificuldade de uso"],u.s)
B.dj=t(["completo","incompleto","faltando pe\xe7a"],u.s)
B.dl=t(["desgastes?\\s+(natural|naturais|de\\s+uso|normal|normais|pelo\\s+uso|pelo\\s+tempo|do\\s+tempo)","desgastad[oa]s?\\s+pelo\\s+(uso|tempo)","(marcas?|riscos?|sinais?)\\s+(leves?\\s+)?(de|do)\\s+uso(\\s+normal)?","desbotad[oa]s?","amarelad[oa]s?\\s+pelo\\s+tempo","a[c\xe7][a\xe3]o\\s+do\\s+tempo","uso\\s+normal"],u.s)
B.dB=t(["mofo","bolor"],u.s)
B.dD=t(["sem vazamento","vazando","entupido"],u.s)
B.dK=t(["pintura","estado","estado_material"],u.s)
B.dU=t(["subindo e descendo bem","travando","com cord\xe3o arrebentado","sem teste"],u.s)
B.e3=t([B.ae,B.af,B.ac],A.U("p<m>"))
B.eh=t(["teto","parede","piso","cobertura","muro","cal\xe7ada","gramado","piscina"],u.s)
B.ep=t(["sinteco","verniz","cera","\xf3leo"],u.s)
B.q=t(["novo","em bom estado","com desgastes","danificado"],u.s)
B.m=new A.a_(0,"escolha")
B.D=new A.a_(1,"multi")
B.O=new A.a_(2,"cor")
B.w=new A.a_(3,"contagem")
B.ak=new A.a_(4,"simnao")
B.al=new A.a_(5,"texto")
B.jF=new A.a_(6,"numero")
B.ev=t([B.m,B.D,B.O,B.w,B.ak,B.al,B.jF],A.U("p<a_>"))
B.ey=t(["Sof\xe1","Poltrona","Mesa de centro","Mesa lateral","Mesa de jantar","Mesa externa","Mesa de escrit\xf3rio","Cadeira","Banqueta","Cama","Colch\xe3o","Criado-mudo","C\xf4moda","Penteadeira","Escrivaninha","Gaveteiro","Aparador","Buffet","Cristaleira","Tapete","Puff","Banco","Espregui\xe7adeira","Ombrelone","Ber\xe7o","Arara de roupas","Enxoval","Lava e seca","Esteira","Bicicleta ergom\xe9trica"],u.s)
B.f8={"Eletrodom\xe9sticos e linha branca":0,"Eletroport\xe1teis e cozinha":1,"Utens\xedlios e lou\xe7as de mesa":2,"Cama, mesa e banho":3,"Colch\xf5es e estofados":4,"Cortinas e persianas":5,"Ar-condicionado e ventila\xe7\xe3o":6,"Chuveiros e aquecedores":7,"Lou\xe7as e cubas":8,"Torneiras e metais sanit\xe1rios":9,"Fechaduras e ferragens":10,"Tintas e vernizes":11,"Pisos e revestimentos":12,"Ilumina\xe7\xe3o e l\xe2mpadas":13,"Portas, janelas e vidros":14,"M\xf3veis e planejados":15,"El\xe9trica e ilumina\xe7\xe3o t\xe9cnica":16,"TVs e eletr\xf4nicos":17,"Seguran\xe7a e comunica\xe7\xe3o":18,"Tubos e conex\xf5es":19,"Piscinas e banheiras":20}
B.cy=t(["Brastemp","Consul","Electrolux","Continental","Esmaltec","Midea","Samsung","LG","Panasonic","Philco","Brit\xe2nia","Fischer","Atlas","Dako","Mueller","Cadence","Mondial"],u.s)
B.cr=t(["Brit\xe2nia","Mondial","Philco","Oster","Arno","Cadence","Philips Walita","Black+Decker","Electrolux","Tramontina","Suggar","Mallory","Wap","Midea"],u.s)
B.aE=t(["Tramontina","Tefal","Rochedo","Panelux","Brinox","Euro Home","Mimo Style","Oxford","Schmidt","Pyrex","Marinex"],u.s)
B.bc=t(["Buddemeyer","Karsten","Santista","Teka","Altenburg","Trussardi","D\xf6hler","Artex"],u.s)
B.db=t(["Ortobom","Castor","Herval","Probel","Simmons","Anjos","Americanflex"],u.s)
B.aL=t(["Hunter Douglas","Luxaflex","Sunflex","Bandalux","Somfy"],u.s)
B.eu=t(["Midea","Samsung","LG","Gree","Elgin","Daikin","Springer","Consul","Electrolux","Carrier","Philco","Fujitsu","Hisense","TCL"],u.s)
B.aX=t(["Lorenzetti","Hydra","Fame","Zagonel","Corona","Cardal","Enerbras","Sintex","Deca","Docol","Fabrimar"],u.s)
B.ef=t(["Deca","Celite","Incepa","Roca","Icasa","Docol","Fabrimar","Logasa","Tramontina","Franke","Eternit","Fiori"],u.s)
B.aM=t(["Deca","Docol","Lorenzetti","Fabrimar","Meber","Hydra","Tramontina","Perflex","Celite","Roca","Blukit","Astra"],u.s)
B.cJ=t(["Papaiz","Pado","Stam","La Fonte","Soprano","Yale","Arouca","Udinese","Haga","Assa Abloy"],u.s)
B.b1=t(["Suvinil","Coral","Sherwin-Williams","Lukscolor","Eucatex","Renner","Iquine","Montana","Sayerlack","Sparlack"],u.s)
B.bt=t(["Portobello","Eliane","Cecrisa","Biancogres","Portinari","Incepa","Deca","Durafloor","Eucafloor","Tarkett","Ceusa","Delta","Embramaco","Elizabeth"],u.s)
B.c7=t(["Philips","Osram","LEDVANCE","Avant","Taschibra","Ourolux","Elgin","Brilia","Blumenau","Stella","Kian","Sylvania"],u.s)
B.dP=t(["Blindex","Cebrace","Saint-Gobain","Guardian","Vivix","Pormade","Eucadoor","Alcoa","Hydro","Weiku"],u.s)
B.cp=t(["Todeschini","Florense","Dell Anno","Ital\xednea","Kappesberg","Itatiaia","Cozimax","Madesa","Bartira","Politorno","Tok&Stok","Etna","SCA"],u.s)
B.bi=t(["Tramontina","Pial Legrand","Legrand","Schneider Electric","Margirius","Fame","Alumbra","Steck","Siemens","WEG","Soprano","Ilumi"],u.s)
B.bR=t(["Samsung","LG","TCL","Philco","Sony","Philips","AOC","Semp","Hisense","Multilaser","Brit\xe2nia"],u.s)
B.dd=t(["Intelbras","HDL","Amelco","Hikvision","Ipec","PPA","Garen","Nice","Rossi","Peccinin"],u.s)
B.ds=t(["Tigre","Amanco Wavin","Fortlev","Acqualimp","Bakof","Krona","Astra","Blukit","Plastilit","Herc","Perflex"],u.s)
B.en=t(["Jacuzzi","Sodramar","Dancor","Nautilus","Hayward","Pentair","Ouro Fino","Albacete","Igui","Fibratec"],u.s)
B.eB=new A.H(B.f8,[B.cy,B.cr,B.aE,B.bc,B.db,B.aL,B.eu,B.aX,B.ef,B.aM,B.cJ,B.b1,B.bt,B.c7,B.dP,B.cp,B.bi,B.bR,B.dd,B.ds,B.en],u.O)
B.eM={fianca:0,titulo:1,credaluga:2,loft:3,credpago:4,garantidora:5}
B.r=new A.H(B.eM,["Seguro fian\xe7a","T\xedtulo de capitaliza\xe7\xe3o","Credaluga","Loft","CredPago","Garantidora"],u.w)
B.f9={"\xe1":0,"\xe0":1,"\xe2":2,"\xe3":3,"\xe9":4,"\xea":5,"\xed":6,"\xf3":7,"\xf4":8,"\xf5":9,"\xfa":10,"\xfc":11,"\xe7":12}
B.eC=new A.H(B.f9,["a","a","a","a","e","e","i","o","o","o","u","u","c"],u.w)
B.eV={Tomada:0,Interruptor:1,"Lumin\xe1ria/l\xe2mpada":2,Ventilador:3,"Ar-condicionado":4,Torneira:5,Registro:6,Ralo:7,"Rodap\xe9":8,"Ma\xe7aneta/fechadura":9,Vidro:10,"Quadro de disjuntores":11,Chuveiro:12,Descarga:13}
B.eD=new A.H(B.eV,["tomadas?","interruptor(es)?","(lumin[a\xe1]rias?|l[a\xe2]mpadas?|spots?|plafons?|pendentes?|arandelas?)","ventiladore?s?","ar[- ]condicionados?","torneiras?","registros?","ralos?","rodap[e\xe9]s?","(ma[c\xe7]anetas?|fechaduras?|trincos?)","vidros?","(disjuntor(es)?|quadro de luz|quadro el[e\xe9]trico)","chuveiros?","(descargas?|v[a\xe1]lvulas? de descarga)"],u.w)
B.eQ={mancha:0,furo:1,trinca:2,descascado:3,umidade:4,quebrado:5,risco:6,sujeira:7,vazamento:8,desgaste:9,"n\xe3o funciona":10}
B.t=new A.H(B.eQ,["manchas?|manchad[oa]s?","furos?|furad[oa]s?|buracos?","trincas?|trincad[oa]s?|rachaduras?|rachad[oa]s?|fissuras?","descascad[oa]s?|descascando|bolhas?","umidade|infiltra[c\xe7](\xe3o|\xf5es)|mofo|bolor","quebrad[oa]s?|danificad[oa]s?|lascad[oa]s?","riscos?|riscad[oa]s?|arranh(\xe3o|\xf5es|ad[oa]s?)","sujeiras?|suj[oa]s?|encardid[oa]s?","vazamentos?|vazando|goteira","desgastes?|desgastad[oa]s?","n\xe3o funciona|n\xe3o acende|n\xe3o aquece|queimad[oa]s?"],u.w)
B.eW={eletrodomestico:0,equipamento:1,ar_condicionado:2,chuveiro:3,aquecedor:4,luminaria:5,pia_gabinete:6,vaso:7,tanque:8,acessorios_banheiro:9,box:10,porta:11,portao:12,janela:13,planejado:14,moveis:15,utensilios:16,enxoval:17,cortina_persiana:18,seguranca:19,piso:20,teto:21,piscina:22,banheira:23,caixa_dagua:24,lareira:25,parede:26}
B.b2=t(["Eletrodom\xe9sticos e linha branca","Eletroport\xe1teis e cozinha","Ar-condicionado e ventila\xe7\xe3o"],u.s)
B.ck=t(["Eletrodom\xe9sticos e linha branca","Ar-condicionado e ventila\xe7\xe3o","El\xe9trica e ilumina\xe7\xe3o t\xe9cnica"],u.s)
B.bH=t(["Ar-condicionado e ventila\xe7\xe3o"],u.s)
B.bg=t(["Ilumina\xe7\xe3o e l\xe2mpadas","El\xe9trica e ilumina\xe7\xe3o t\xe9cnica"],u.s)
B.d9=t(["Lou\xe7as e cubas","Torneiras e metais sanit\xe1rios","M\xf3veis e planejados"],u.s)
B.ei=t(["Lou\xe7as e cubas","Torneiras e metais sanit\xe1rios"],u.s)
B.bM=t(["Torneiras e metais sanit\xe1rios","Lou\xe7as e cubas"],u.s)
B.T=t(["Fechaduras e ferragens","Portas, janelas e vidros"],u.s)
B.a0=t(["M\xf3veis e planejados"],u.s)
B.by=t(["M\xf3veis e planejados","Colch\xf5es e estofados"],u.s)
B.dg=t(["Pisos e revestimentos"],u.s)
B.Z=t(["Tintas e vernizes"],u.s)
B.ce=t(["Piscinas e banheiras","Tubos e conex\xf5es"],u.s)
B.dI=t(["Piscinas e banheiras","Lou\xe7as e cubas"],u.s)
B.eE=new A.H(B.eW,[B.b2,B.ck,B.bH,B.A,B.A,B.bg,B.d9,B.p,B.ei,B.bM,B.i,B.T,B.T,B.i,B.a0,B.by,B.a_,B.a6,B.V,B.K,B.dg,B.Z,B.ce,B.dI,B.X,B.A,B.Z],u.O)
B.L=new A.H(B.v,[],u.O)
B.u=new A.H(B.v,[],A.U("H<b,@>"))
B.a9=new A.H(B.v,[],A.U("H<b,t?>"))
B.aa=new A.H(B.v,[],A.U("H<@,@>"))
B.eR={teto:0,parede:1,piso:2}
B.aK=t(["Ventilador de teto","Lustre","Pendente"],u.s)
B.cS=t(["Ventilador de parede"],u.s)
B.bp=t(["Ventilador de coluna"],u.s)
B.eG=new A.H(B.eR,[B.aK,B.cS,B.bp],u.O)
B.f2={parede:0,teto:1,porta:2,janela:3}
B.f4={bege:0}
B.C=new A.I(B.f4,1,u.M)
B.eH=new A.H(B.f2,[B.C,B.C,B.C,B.C],A.U("H<b,bb<b>>"))
B.f3={aquecedor:0}
B.eg=t(["Rinnai","Komeco","Lorenzetti","Bosch","Rheem","Orbis","Heliotek","Soletrol","Cumulus"],u.s)
B.eI=new A.H(B.f3,[B.eg],u.O)
B.eJ=new A.bV(0,"painel")
B.eK=new A.bV(1,"vazio")
B.e2=t(["vidro","pl\xe1stico","aramado"],u.s)
B.fc=new A.m("Tipo",B.c,B.e2,B.c,!1,!1,"",B.c)
B.cT=t(["embutida","deslizante","basculante"],u.s)
B.e4=t(["inox","pl\xe1stico"],u.s)
B.fi=new A.m("Tipo",B.cT,B.e4,B.a1,!0,!0,"",B.c)
B.bq=t(["tipo concha","tipo al\xe7a","fecho"],u.s)
B.cQ=t(["alum\xednio","pl\xe1stico","inox"],u.s)
B.fj=new A.m("Tipo",B.bq,B.cQ,B.i,!0,!1,"",B.c)
B.ad=new A.m("Tipo",B.c,null,B.c,!0,!0,"",B.c)
B.ex=t(["de correr","fixa","de abrir","pivotante"],u.s)
B.cR=t(["vidro temperado incolor","vidro temperado fum\xea","vidro jateado","vidro canelado","acr\xedlico","policarbonato"],u.s)
B.fw=new A.m("Tipo",B.ex,B.cR,B.i,!0,!0,"",B.c)
B.aW=t(["tubular (barra)","em H","tipo bola","tipo al\xe7a"],u.s)
B.bZ=t(["inox","alum\xednio","alum\xednio cromado","acr\xedlico"],u.s)
B.fx=new A.m("Tipo",B.aW,B.bZ,B.i,!0,!1,"",B.c)
B.cn=t(["el\xe9trico","a vapor","a g\xe1s"],u.s)
B.a8=t(["Piscinas e banheiras","Chuveiros e aquecedores"],u.s)
B.fz=new A.m("Tipo",B.cn,B.c,B.a8,!0,!0,"",B.c)
B.e8=t(["de silicone","de borracha","escova","perfil de veda\xe7\xe3o"],u.s)
B.fD=new A.m("Tipo",B.e8,B.c,B.c,!1,!1,"",B.c)
B.aP=t(["pl\xe1stico","vidro","aramado"],u.s)
B.fG=new A.m("Tipo",B.c,B.aP,B.c,!1,!1,"",B.c)
B.bb=t(["tipo bola","tipo fecho","magn\xe9tico"],u.s)
B.bD=t(["inox","alum\xednio","acr\xedlico"],u.s)
B.fH=new A.m("Tipo",B.bb,B.bD,B.i,!0,!0,"",B.c)
B.b3=t(["tecido","couro","couro sint\xe9tico","veludo","linho","suede","madeira","palhinha","pl\xe1stico"],u.s)
B.es=t(["Colch\xf5es e estofados","M\xf3veis e planejados"],u.s)
B.fI=new A.m("Tipo",B.c,B.b3,B.es,!1,!1,"",B.c)
B.eA=t(["madeira","MDF","MDP","metal","inox","alum\xednio","vidro","m\xe1rmore","granito","pl\xe1stico","tecido"],u.s)
B.fM=new A.m("Tipo",B.c,B.eA,B.a0,!1,!1,"",B.c)
B.cx=t(["deslizante","basculante","pivotante","de enrolar","de garagem"],u.s)
B.fR=new A.m("Tipo",B.cx,B.c,B.K,!0,!0,"",B.c)
B.bC=t(["de embutir","de sobrepor","pendente","de trilho","de parede"],u.s)
B.dT=t(["pl\xe1stico","acr\xedlico","vidro","metal","alum\xednio","madeira","cristal","gesso","tecido"],u.s)
B.fV=new A.m("Tipo",B.bC,B.dT,B.a5,!1,!0,"",B.c)
B.em=t(["superior","inferior","lateral","de parede"],u.s)
B.bG=t(["alum\xednio","alum\xednio cromado","alum\xednio branco","alum\xednio preto","inox"],u.s)
B.fX=new A.m("Tipo",B.em,B.bG,B.i,!1,!0,"",B.c)
B.cD=t(["de filtragem","de hidromassagem","de calor"],u.s)
B.h0=new A.m("Tipo",B.cD,B.c,B.a8,!0,!0,"",B.c)
B.bU=t(["simples","dupla","com rolamento"],u.s)
B.bW=t(["nylon","inox","alum\xednio"],u.s)
B.h5=new A.m("Tipo",B.bU,B.bW,B.i,!0,!0,"",B.c)
B.eN={teto:0,tetos:1,porta:2,portas:3,janela:4,janelas:5,piso:6,pisos:7}
B.jp=new A.I(B.eN,8,u.M)
B.eZ={danificado:0,incompleto:1,"faltando pe\xe7a":2,"n\xe3o funciona":3,enroscando:4,arrastando:5,"com dificuldade de uso":6,vazando:7,entupido:8,"n\xe3o gela":9,"saindo do trilho":10,desalinhada:11,emperrada:12,emperrado:13,"sem trancar":14,travando:15,"com cord\xe3o arrebentado":16,pingando:17,"descarga fraca":18,disparando:19,"n\xe3o aciona":20,"n\xe3o acende":21,piscando:22,"com barulho":23,"balan\xe7ando":24,"n\xe3o abre":25,"sem pilhas":26}
B.ag=new A.I(B.eZ,27,u.M)
B.eL={componentes:0,acessorios:1,luminarias:2,lampadas:3,compartimentos:4,pecas:5}
B.M=new A.I(B.eL,6,u.M)
B.eT={led:0,tetra:1,inox:2,hdmi:3,usb:4,bivolt:5,"fum\xea":6,fume:7,bege:8,cinza:9,rosa:10,laranja:11,vinho:12,creme:13,gelo:14,areia:15,grafite:16,tv:17,pvc:18,mdf:19,mdp:20,abs:21,ok:22,"hi-wall":23,split:24,blackout:25,"rol\xf4":26,rolo:27,smart:28,"wi-fi":29,wifi:30,gourmet:31,standard:32,premium:33,"off-white":34,pet:35,a:36,v:37}
B.jq=new A.I(B.eT,38,u.M)
B.f0={porta:0,guarda:1,para:2,quebra:3,corta:4,limpa:5,lava:6,beija:7,conta:8}
B.jr=new A.I(B.f0,9,u.M)
B.f5={com:0,e:1,que:2,mas:3,"por\xe9m":4,porem:5,"est\xe1":6,esta:7,"est\xe3o":8,estao:9,apresenta:10,apresentam:11,apresentando:12,"tamb\xe9m":13,tambem:14,ainda:15,porque:16,pois:17}
B.js=new A.I(B.f5,18,u.M)
B.eX={"sof\xe1":0,sofa:1,sistema:2,problema:3,dia:4,mapa:5,programa:6,clima:7,spa:8,pijama:9,cinema:10,tema:11,drama:12,esquema:13,telefonema:14,diagrama:15,idioma:16}
B.jt=new A.I(B.eX,17,u.M)
B.f_={porta:0,guarda:1,para:2,quebra:3,corta:4,limpa:5,lava:6}
B.ju=new A.I(B.f_,7,u.M)
B.eS={skimmer:0,sprinkler:1,freezer:2,cooler:3,boiler:4,timer:5,dimmer:6,router:7,roteador:8,puff:9,cooktop:10,spot:11,plafon:12,tag:13,kit:14,deck:15,box:16,display:17,mouse:18,notebook:19,tablet:20,rack:21,closet:22,split:23}
B.jv=new A.I(B.eS,24,u.M)
B.f6={teto:0,parede:1,porta:2,janela:3}
B.ah=new A.I(B.f6,4,u.M)
B.eO={_componentes:0,_defeitos:1,_reparos:2,_reparos_manuais:3,defeitos:4,defeitos_quanto:5,defeitos_local:6,observacao:7}
B.ai=new A.I(B.eO,8,u.M)
B.fa={de:0,do:1,da:2,dos:3,das:4,com:5,sem:6,em:7,para:8,tipo:9,no:10,na:11,a:12,e:13,ou:14,"(":15,"at\xe9":16}
B.jw=new A.I(B.fa,17,u.M)
B.eY={TV:0,LED:1,PVC:2,MDF:3,MDP:4,WC:5,USB:6,BTU:7,BTUS:8,CFTV:9,PCD:10,EPS:11,PU:12,AC:13,UV:14,DVR:15,NVR:16,HD:17,LCD:18,OLED:19,QLED:20,PET:21,ABC:22,GLP:23,SPA:24,BP:25,ACM:26,WPC:27,HDMI:28,RJ:29,NBR:30,SPDA:31,QDC:32,QGBT:33}
B.jx=new A.I(B.eY,34,u.M)
B.eU={acessorios_banheiro:0,chaves:1,utensilios:2,enxoval:3}
B.N=new A.I(B.eU,4,u.M)
B.f7={vidro:0,louca:1,revestimento:2,calcada:3,torneira:4,hidraulica:5,eletrico:6,ventilador:7,chuveiro:8,lampada:9}
B.jy=new A.I(B.f7,10,u.M)
B.fb={chave:0,parede:1,estante:2,base:3,rede:4,ponte:5,haste:6,"h\xe9lice":7,helice:8,"chamin\xe9":9,chamine:10,"p\xe1":11,pa:12,central:13,luz:14,cruz:15,tag:16,"\xe1rvore":17,arvore:18,torre:19,lente:20,fonte:21,laje:22,tv:23,cor:24,flor:25,"superf\xedcie":26,superficie:27,"s\xe9rie":28,serie:29,pele:30,neve:31,grade:32,tomada:33,mesa:34,vez:35,foz:36,voz:37,nuvem:38,garagem:39,vagem:40,imagem:41,abertura:42,lareira:43,cerca:44,trave:45,"\xe1gua":46,agua:47,boia:48,"b\xf3ia":49,estrutura:50,calha:51,colher:52,corrente:53,mulher:54,tampa:55,gaiola:56}
B.jz=new A.I(B.fb,57,u.M)
B.eP={"sem pintura":0}
B.aj=new A.I(B.eP,1,u.M)
B.f1={nem:0,ou:1,e:2,nenhum:3,nenhuma:4,nenhuns:5,nenhumas:6,qualquer:7}
B.jA=new A.I(B.f1,8,u.M)
B.jB=new A.bc(0,"emRevisao")
B.jC=new A.bc(1,"liberada")
B.jD=new A.bc(2,"emContestacao")
B.jE=new A.bc(3,"encerrada")
B.jG=A.mR("t")})();(function staticFields(){$.ae=A.a([],u.B)
$.ii=null
$.hZ=null
$.hY=null
$.ex=A.a([],A.U("p<k<t>?>"))
$.dQ=null
$.ht=B.cX
$.cm=null
$.f3=null})();(function lazyInitializers(){var t=hunkHelpers.lazyFinal
t($,"mT","ji",()=>A.j6("_$dart_dartClosure"))
t($,"mS","hQ",()=>A.j6("_$dart_dartClosure_dartJSInterop"))
t($,"np","jK",()=>A.a([new J.cE()],A.U("p<c0>")))
t($,"n7","jv",()=>A.aN(A.ep({
toString:function(){return"$receiver$"}})))
t($,"n8","jw",()=>A.aN(A.ep({$method$:null,
toString:function(){return"$receiver$"}})))
t($,"n9","jx",()=>A.aN(A.ep(null)))
t($,"na","jy",()=>A.aN(function(){var $argumentsExpr$="$arguments$"
try{null.$method$($argumentsExpr$)}catch(s){return s.message}}()))
t($,"nd","jB",()=>A.aN(A.ep(void 0)))
t($,"ne","jC",()=>A.aN(function(){var $argumentsExpr$="$arguments$"
try{(void 0).$method$($argumentsExpr$)}catch(s){return s.message}}()))
t($,"nc","jA",()=>A.aN(A.iv(null)))
t($,"nb","jz",()=>A.aN(function(){try{null.$method$}catch(s){return s.message}}()))
t($,"ng","jE",()=>A.aN(A.iv(void 0)))
t($,"nf","jD",()=>A.aN(function(){try{(void 0).$method$}catch(s){return s.message}}()))
t($,"mU","jj",()=>A.f("^([+-]?\\d{4,6})-?(\\d\\d)-?(\\d\\d)(?:[ T](\\d\\d)(?::?(\\d\\d)(?::?(\\d\\d)(?:[.,](\\d+))?)?)?( ?[zZ]| ?([-+])(\\d\\d)(?::?(\\d\\d))?)?)?$",!0,!1))
t($,"ni","de",()=>A.j9(B.jG))
t($,"nm","jH",()=>A.f("^[a-z\xe0-\xfa]+(ad|id)[oa]s?$|^(solt|abert|tort|part)[oa]s?$",!1,!1))
t($,"nq","jL",()=>A.f("^("+B.t.gad().I(0,"|")+")$",!1,!0))
t($,"nj","df",()=>A.f("(parede|teto|forro|alvenaria|tijolo|concreto|reboco|embo[c\xe7]o|chapisco|fachada|muro|mureta|platibanda|parapeito|viga|pilar|laje|baldrame|funda[c\xe7][a\xe3]o|sapata|marquise|sacada|varanda|cal[c\xe7]ada|passeio|contrapiso|piso\\s+externo|churrasqueira)",!1,!0))
t($,"nl","hS",()=>A.f("(porta|janela|piso|rodap[e\xe9]|batente|vidro|soleira|assoalho|laminado|cer[a\xe2]mica|porcelanato|azulejo|interruptor|tomada|espelho|lumin\xe1ria|luminaria|plafon|lustre|cortina|trilho|arm\xe1rio|armario|box|pia|bancada|tampo)",!1,!0))
t($,"nk","jG",()=>A.f("(?<![a-z\xe0-\xfa])(sem|nenhum[a]?|aus[e\xea]ncia\\s+de|isent[oa]s?\\s+de|livre\\s+de|n\xe3o|nao)(?![a-z\xe0-\xfa])",!1,!0))
t($,"nh","jF",()=>A.f("(?<![a-z\xe0-\xfa])(?<!n\xe3o\\s)(?<!nao\\s)(com|h\xe1|ha|apresenta|apresentando|possui|tem|mas|por\xe9m|porem|contudo|entretanto|exceto|apenas|s\xf3)(?![a-z\xe0-\xfa])",!1,!0))
t($,"mV","jk",()=>{var s,r=u.N,q=A.E(r,A.U("bb<b>"))
q.j(0,"Planejados",A.e(["parede","piso"],r))
q.j(0,"M\xf3veis",A.e(["piso"],r))
q.j(0,"Mesas e cadeiras",A.e(["piso"],r))
q.j(0,"Utens\xedlios dom\xe9sticos",A.e(["piso"],r))
q.j(0,"Eletrodom\xe9sticos",A.e(["piso"],r))
q.j(0,"Geladeira",A.e(["piso"],r))
q.j(0,"M\xe1quina de lavar",A.e(["piso"],r))
q.j(0,"Fog\xe3o",A.e(["piso"],r))
q.j(0,"Cooktop",A.e(["piso","parede"],r))
q.j(0,"Forno de embutir",A.e(["piso","parede"],r))
q.j(0,"Guarda-roupa",A.e(["piso","parede"],r))
q.j(0,"Vaso sanit\xe1rio",A.e(["piso"],r))
q.j(0,"Tanque",A.e(["piso"],r))
q.j(0,"Churrasqueira",A.e(["piso"],r))
q.j(0,"Banheira",A.e(["piso"],r))
q.j(0,"Pia e gabinete",A.e(["piso","parede"],r))
q.j(0,"Box",A.e(["piso","parede"],r))
q.j(0,"Chuveiro",A.e(["parede"],r))
q.j(0,"Aquecedor",A.e(["parede"],r))
q.j(0,"Espelheira",A.e(["parede"],r))
q.j(0,"Painel de TV",A.e(["parede"],r))
q.j(0,"Ar-condicionado",A.e(["parede","teto"],r))
q.j(0,"Persiana",A.e(["janela","parede"],r))
q.j(0,"Cortinas",A.e(["janela","parede"],r))
q.j(0,"Tela de prote\xe7\xe3o",A.e(["janela","parede"],r))
q.j(0,"Cortina de vidro",A.e(["parede","piso"],r))
q.j(0,"Toldo",A.e(["teto","parede"],r))
q.j(0,"Guarda-corpo",A.e(["piso","parede"],r))
q.j(0,"Corrim\xe3o e guarda-corpo",A.e(["piso","parede"],r))
q.j(0,"Motor do port\xe3o",A.e(["port\xe3o"],r))
q.j(0,"Coifa",A.e(["parede"],r))
q.j(0,"Micro-ondas",A.e(["piso","parede"],r))
q.j(0,"Lava-lou\xe7as",A.e(["piso"],r))
q.j(0,"Freezer",A.e(["piso"],r))
q.j(0,"Cafeteira",A.e(["piso","parede"],r))
q.j(0,"Bebedouro",A.e(["piso","parede"],r))
q.j(0,"Balc\xe3o",A.e(["piso"],r))
q.j(0,"Estante",A.e(["piso","parede"],r))
q.j(0,"Extintor",A.e(["parede","piso"],r))
q.j(0,"Quadro de energia",A.e(["parede"],r))
q.j(0,"Acess\xf3rios",A.e(["parede"],r))
q.j(0,"Interfone",A.e(["parede"],r))
q.j(0,"Projetor",A.e(["teto","parede"],r))
q.j(0,"Barra de apoio",A.e(["parede"],r))
q.j(0,"Varal",A.e(["piso","teto","parede"],r))
q.j(0,"Forno de pizza",A.e(["piso"],r))
q.j(0,"Ilumina\xe7\xe3o",A.e(["teto","parede","piso"],r))
q.j(0,"Ilumina\xe7\xe3o externa",A.e(["parede","piso","teto"],r))
q.j(0,"Bid\xea",A.e(["piso"],r))
q.j(0,"Hidromassagem/ofur\xf4",A.e(["piso"],r))
q.j(0,"Nicho",A.e(["parede"],r))
q.j(0,"Exaustor",A.e(["parede","teto"],r))
q.j(0,"Bancada",A.e(["parede","piso"],r))
q.j(0,"Filtro de \xe1gua",A.e(["parede"],r))
q.j(0,"Lareira",A.e(["parede","piso"],r))
q.j(0,"Caixa d'\xe1gua",A.e(["teto","piso"],r))
q.j(0,"Calhas e rufos",A.e(["teto","parede"],r))
q.j(0,"Sauna",A.e(["piso","parede"],r))
q.j(0,"Chuveir\xe3o",A.e(["piso","parede"],r))
q.j(0,"Deck",A.e(["piso"],r))
q.j(0,"Secadora",A.e(["piso"],r))
q.j(0,"Casa de m\xe1quinas",A.e(["piso"],r))
q.j(0,"Motor e filtro",A.e(["piso"],r))
q.j(0,"Aquecimento",A.e(["piso","parede"],r))
q.j(0,"Ilumina\xe7\xe3o da piscina",A.e(["piso","parede"],r))
q.j(0,"Interfone externo",A.e(["parede","port\xe3o"],r))
for(s=0;s<30;++s)q.j(0,B.ey[s],A.e(["piso"],r))
q.j(0,"TV",A.e(["parede","piso"],r))
q.j(0,"Ventilador",A.e(["teto","parede","piso"],r))
q.j(0,"Espelho",A.e(["parede","piso"],r))
q.j(0,"Depurador",A.e(["parede"],r))
q.j(0,"Purificador de \xe1gua",A.e(["parede","piso"],r))
q.j(0,"Caixa de som",A.e(["parede","piso"],r))
q.j(0,"Soundbar",A.e(["parede","piso"],r))
q.j(0,"Climatizador",A.e(["piso","parede"],r))
q.j(0,"Computador",A.e(["piso"],r))
q.j(0,"Monitor",A.e(["piso","parede"],r))
q.j(0,"Impressora",A.e(["piso"],r))
q.j(0,"Roteador",A.e(["parede","piso"],r))
q.j(0,"Ferro de passar",A.e(["piso"],r))
q.j(0,"Liquidificador",A.e(["piso"],r))
q.j(0,"Air fryer",A.e(["piso"],r))
q.j(0,"Frigobar",A.e(["piso"],r))
q.j(0,"Adega",A.e(["piso","parede"],r))
q.j(0,"Arm\xe1rio a\xe9reo",A.e(["parede"],r))
q.j(0,"Paneleiro",A.e(["parede","piso"],r))
q.j(0,"Torre quente",A.e(["parede","piso"],r))
q.j(0,"Arm\xe1rio inferior",A.e(["parede","piso"],r))
q.j(0,"Arm\xe1rio",A.e(["parede","piso"],r))
q.j(0,"Cabeceira",A.e(["parede"],r))
q.j(0,"Rack",A.e(["piso","parede"],r))
q.j(0,"Home theater",A.e(["parede","piso"],r))
q.j(0,"Sapateira",A.e(["piso","parede"],r))
q.j(0,"Lustre",A.e(["teto"],r))
q.j(0,"Pendente",A.e(["teto"],r))
q.j(0,"Lumin\xe1ria",A.e(["teto","parede","piso"],r))
q.j(0,"Arandela",A.e(["parede"],r))
q.j(0,"Fita de LED",A.e(["teto","parede"],r))
q.j(0,"Trilho de spots",A.e(["teto"],r))
q.j(0,"Refletor",A.e(["parede","teto","piso"],r))
q.j(0,"Poste de luz",A.e(["piso"],r))
q.j(0,"Balizador",A.e(["piso","parede"],r))
q.j(0,"Espeto de jardim",A.e(["piso"],r))
q.j(0,"Ilha",A.e(["piso"],r))
q.j(0,"Ilha de closet",A.e(["piso"],r))
q.j(0,"Nichos",A.e(["parede"],r))
q.j(0,"Bar",A.e(["piso","parede"],r))
q.j(0,"Arm\xe1rio de vassoura",A.e(["parede","piso"],r))
q.j(0,"Nicho de m\xe1quinas",A.e(["parede","piso"],r))
q.j(0,"Painel ripado",A.e(["parede"],r))
q.j(0,"Maleiro",A.e(["parede"],r))
q.j(0,"Cabideiro",A.e(["parede"],r))
q.j(0,"Bancada de trabalho",A.e(["parede","piso"],r))
q.j(0,"Closet",A.e(["parede","piso"],r))
q.j(0,"Ventilador de teto",A.e(["teto"],r))
q.j(0,"Toalheiro t\xe9rmico",A.e(["parede"],r))
q.j(0,"Piso aquecido",A.e(["piso"],r))
q.j(0,"Fechadura digital",A.e(["parede","porta"],r))
q.j(0,"V\xeddeo porteiro",A.e(["parede"],r))
q.j(0,"C\xe2meras",A.e(["parede","teto"],r))
q.j(0,"Central de automa\xe7\xe3o",A.e(["parede"],r))
q.j(0,"Som ambiente",A.e(["teto","parede"],r))
q.j(0,"Persiana motorizada",A.e(["janela","parede"],r))
q.j(0,"Aquecimento solar",A.e(["teto","piso"],r))
q.j(0,"Gerador",A.e(["piso"],r))
return q})
t($,"n6","ju",()=>{var s,r,q=A.a([],A.U("p<+(bz,b)>"))
for(s=0;s<42;++s){r=B.cd[s]
q.push(new A.d(A.f("\\b"+r.a+"\\b",!1,!0),r.b))}return q})
t($,"mY","hR",()=>A.f("\\s+",!0,!1))
t($,"n3","jr",()=>A.f("(pintura\\s[^,;.]*\\bnov[ao]s?)\\s*,?\\s*em bom estado\\b",!1,!0))
t($,"n1","jp",()=>A.f("(?<![\\d,.])\\b(10|[1-9]) ([a-z\xe0-\xfa]{3,})",!1,!0))
t($,"mX","jl",()=>A.f("\\s+([,.;:])",!0,!1))
t($,"n5","jt",()=>A.f("([,;:])(?=[^\\s\\d])",!0,!1))
t($,"n4","js",()=>A.f("\\.{2,}",!0,!1))
t($,"n_","jn",()=>A.f("([.!?] )([a-z\xe0-\xfa])",!0,!0))
t($,"mZ","jm",()=>A.f("[.!?]$",!0,!1))
t($,"n2","jq",()=>{var s=u.N,r=A.ie(B.Y,!0,s)
B.b.G(r,B.y)
r=B.b.I(r,"|")
s=A.ie(B.Y,!0,s)
B.b.G(s,B.y)
return A.f("\\b("+r+") e ("+B.b.I(s,"|")+") (complet|nov|danificad|quebrad|solt|instalad|limp|encardid)[oa]\\b",!1,!0)})
t($,"n0","jo",()=>{var s,r,q=A.a([],A.U("p<+(b,bz)>"))
for(s=0;s<6;++s){r=B.bj[s]
q.push(new A.d(r,A.f("\\b"+r+"\\b",!1,!0)))}return q})
t($,"nn","jI",()=>{var s,r,q=A.a([],A.U("p<+(b,bz)>"))
for(s=0;s<11;++s){r=B.b7[s]
q.push(new A.d(r.a,A.lE(r.b)))}return q})
t($,"no","jJ",()=>{var s,r,q=A.a([],A.U("p<+(bz,b)>"))
for(s=0;s<10;++s){r=B.c8[s]
q.push(new A.d(A.f(r.a,!1,!0),r.b))}return q})})();(function nativeSupport(){!function(){var t=function(a){var n={}
n[a]=1
return Object.keys(hunkHelpers.convertToFastObject(n))[0]}
v.getIsolateTag=function(a){return t("___dart_"+a+v.isolateTag)}
var s="___dart_isolate_tags_"
var r=Object[s]||(Object[s]=Object.create(null))
var q="_ZxYxX"
for(var p=0;;p++){var o=t(q+"_"+p+"_")
if(!(o in r)){r[o]=1
v.isolateTag=o
break}}}()
hunkHelpers.setOrUpdateInterceptorsByTag({})
hunkHelpers.setOrUpdateLeafTags({})})()
Function.prototype.$0=function(){return this()}
Function.prototype.$2=function(a,b){return this(a,b)}
Function.prototype.$1=function(a){return this(a)}
Function.prototype.$2$0=function(){return this()}
Function.prototype.$1$1=function(a){return this(a)}
Function.prototype.$3=function(a,b,c){return this(a,b,c)}
Function.prototype.$1$0=function(){return this()}
Function.prototype.$4=function(a,b,c,d){return this(a,b,c,d)}
Function.prototype.$1$2=function(a,b){return this(a,b)}
Function.prototype.$2$1=function(a){return this(a)}
convertAllToFastObject(w)
convertToFastObject($);(function(a){if(typeof document==="undefined"){a(null)
return}if(typeof document.currentScript!="undefined"){a(document.currentScript)
return}var t=document.scripts
function onLoad(b){for(var r=0;r<t.length;++r){t[r].removeEventListener("load",onLoad,false)}a(b.target)}for(var s=0;s<t.length;++s){t[s].addEventListener("load",onLoad,false)}})(function(a){v.currentScript=a
var t=A.mn
if(typeof dartMainRunner==="function"){dartMainRunner(t,[])}else{t([])}})})()
//# sourceMappingURL=dominio.js.map
