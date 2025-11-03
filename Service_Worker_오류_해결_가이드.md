# ?”§ Service Worker ë°?CSP ?¤ë¥˜ ?´ê²° ê°€?´ë“œ

## ?š¨ **ë°œìƒ???¤ë¥˜??*

### 1. Service Worker API unavailable ?¤ë¥˜
```
Exception while loading service worker: Error: Service Worker API unavailable.
The current context is NOT secure.
```

### 2. Google Analytics CSP ?„ë°˜ ?¤ë¥˜
```
Refused to load the script 'https://www.googletagmanager.com/gtag/js?l=dataLayer&id=G-4RG8QBWDPG' 
because it violates the following Content Security Policy directive
```

## ??**?´ê²° ë°©ë²•**

### A. Service Worker ë¹„í™œ?±í™”
- **?Œì¼**: `my_cross_app/build/web/flutter_bootstrap.js`
- **ë³€ê²½ì‚¬??*: Service Worker ?¤ì •??ì£¼ì„ ì²˜ë¦¬?˜ì—¬ HTTP ?˜ê²½?ì„œ ?¤ë¥˜ ë°©ì?

```javascript
_flutter.loader.load({
  // Service Worker ë¹„í™œ?±í™” (HTTP ?˜ê²½?ì„œ ?¤ë¥˜ ë°©ì?)
  // serviceWorkerSettings: {
  //   serviceWorkerVersion: "3970512152"
  // }
});
```

### B. Google Analytics ?œê±°
- **?Œì¼**: `my_cross_app/web/index.html`
- **ë³€ê²½ì‚¬??*: Firebase Analytics ê´€??ì½”ë“œ ?œê±°

```javascript
// Analytics ?œê±°??Firebase ?¤ì •
import { initializeApp } from "https://www.gstatic.com/firebasejs/12.3.0/firebase-app.js";
import { getFirestore } from "https://www.gstatic.com/firebasejs/12.3.0/firebase-firestore.js";
import { getStorage } from "https://www.gstatic.com/firebasejs/12.3.0/firebase-storage.js";
// Analytics import ?œê±°??

const firebaseConfig = {
  // measurementId ?œê±°??
  apiKey: "<set-via-local-config>",
  authDomain: "heritageservices-23a6c.firebaseapp.com",
  projectId: "heritageservices-23a6c",
  storageBucket: "heritageservices-23a6c.firebasestorage.app",
  messagingSenderId: "661570902154",
  appId: "1:661570902154:web:17d16562436aa476da3573"
};
```

### C. CSP ?¤ì • ê°•í™”
- **?Œì¼**: `my_cross_app/web/index.html` ë°?`nginx.conf`
- **ë³€ê²½ì‚¬??*: `script-src-elem` ì§€?œì–´ ì¶”ê?

```html
<meta http-equiv="Content-Security-Policy" content="default-src *; img-src * data: blob:; media-src * data: blob:; connect-src *; script-src * 'unsafe-inline' 'unsafe-eval'; style-src * 'unsafe-inline'; font-src * data:; frame-ancestors *; script-src-elem * 'unsafe-inline' 'unsafe-eval';">
```

## ?? **ë°°í¬ ?¤í–‰ ëª…ë ¹??*

### 1. **??ë°°í¬ ?Œì¼ ?…ë¡œ??*
```bash
# service_worker_fix.tar.gz ?Œì¼???œë²„???…ë¡œ??
scp service_worker_fix.tar.gz user@210.117.181.115:/path/to/deployment/
```

### 2. **?œë²„?ì„œ ë°°í¬ ?¤í–‰**
```bash
# ?œë²„ ?‘ì†
ssh user@210.117.181.115

# ê¸°ì¡´ ?œë¹„??ì¤‘ì?
docker-compose down

# ???Œì¼ ?•ì¶• ?´ì œ
tar -xzf service_worker_fix.tar.gz

# ?????Œì¼ ë³µì‚¬
cp -r my_cross_app/build/web/* /path/to/your/web/directory/

# Nginx ?¤ì • ?ìš©
cp nginx.conf /etc/nginx/conf.d/default.conf
nginx -t
systemctl restart nginx

# Docker ì»¨í…Œ?´ë„ˆ ?¬ì‹œ??
docker-compose up -d
```

### 3. **?ŒìŠ¤??ë°??•ì¸**
```bash
# ?????‘ì†
# http://210.117.181.115:3001/#/home

# ë¸Œë¼?°ì? ê°œë°œ???„êµ¬?ì„œ ?•ì¸
# F12 ??Console ??—???¤ë¥˜ ?•ì¸
# - Service Worker ?¤ë¥˜ê°€ ?¬ë¼?¸ì•¼ ??
# - Google Analytics CSP ?¤ë¥˜ê°€ ?¬ë¼?¸ì•¼ ??
```

## ?“ **?˜ì •???Œì¼ ëª©ë¡**

1. **`my_cross_app/build/web/flutter_bootstrap.js`**
   - Service Worker ?¤ì • ë¹„í™œ?±í™”

2. **`my_cross_app/web/index.html`**
   - Google Analytics ?œê±°
   - CSP ?¤ì •??`script-src-elem` ì¶”ê?

3. **`nginx.conf`**
   - CSP ?¤ë”??`script-src-elem` ì§€?œì–´ ì¶”ê?

## ?¯ **?ˆìƒ ê²°ê³¼**

ë°°í¬ ?„ë£Œ ??
- ??Service Worker ?¤ë¥˜ê°€ ?„ì „???¬ë¼ì§?
- ??Google Analytics CSP ?„ë°˜ ?¤ë¥˜ê°€ ?¬ë¼ì§?
- ?????±ì´ HTTP ?˜ê²½?ì„œ ?•ìƒ ?‘ë™
- ??ëª¨ë“  ê¸°ëŠ¥???¤ë¥˜ ?†ì´ ?‘ë™

## ?” **ë¬¸ì œ ?´ê²°**

### ?¬ì „???¤ë¥˜ê°€ ë°œìƒ?œë‹¤ë©?
1. **ë¸Œë¼?°ì? ìºì‹œ ?„ì „ ?? œ**: `Ctrl+Shift+Delete`
2. **?œí¬ë¦?ëª¨ë“œ?ì„œ ?ŒìŠ¤??*: ???œí¬ë¦?ì°½ì—???‘ì†
3. **ì»¨í…Œ?´ë„ˆ ?¬ì‹œ??*: `docker-compose restart heritage-web`
4. **Nginx ?¤ì • ?•ì¸**: `nginx -t`ë¡??¤ì • ë¬¸ë²• ?•ì¸

?´ì œ ?¤ë¥˜ ?†ëŠ” ???±ì„ ë°°í¬?????ˆìŠµ?ˆë‹¤! ??





