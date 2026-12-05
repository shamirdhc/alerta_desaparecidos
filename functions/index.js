const crypto = require("crypto");
const {onDocumentCreated, onDocumentUpdated, onDocumentWritten} = require("firebase-functions/v2/firestore");
const {onSchedule} = require("firebase-functions/v2/scheduler");
const {onCall, onRequest, HttpsError} = require("firebase-functions/v2/https");
const {defineSecret} = require("firebase-functions/params");
const admin = require("firebase-admin");

// Inicializar Firebase Admin
admin.initializeApp();

const geminiApiKeySecret = defineSecret("GEMINI_API_KEY");
const syncApiSecret = defineSecret("SYNC_API_SECRET");

const SUPERADMIN_EMAIL = "shamirdhc2022@gmail.com";
const GEMINI_PROXY_MODELS = [
    "gemini-3.5-flash-lite",
    "gemini-flash-lite-latest",
    "gemini-3.8-flash",
    "gemini-3.5-flash",
];

function maskPhone(phone) {
    if (!phone || typeof phone !== "string") return "***";
    const clean = phone.trim();
    if (clean.length <= 4) return "****";
    return `${"*".repeat(Math.max(4, clean.length - 4))}${clean.slice(-4)}`;
}

function safeTimingEqual(a, b) {
    if (typeof a !== "string" || typeof b !== "string") return false;
    const bufA = Buffer.from(a);
    const bufB = Buffer.from(b);
    if (bufA.length !== bufB.length) return false;
    return crypto.timingSafeEqual(bufA, bufB);
}

async function isPoliceUser(uid, tokenClaims = {}) {
    if (!uid) return false;
    if (tokenClaims?.police === true || tokenClaims?.admin === true || tokenClaims?.rol === "superadmin") {
        return true;
    }
    const email = String(tokenClaims?.email || "").trim().toLowerCase();
    if (email === SUPERADMIN_EMAIL && tokenClaims?.email_verified === true) {
        return true;
    }
    const doc = await admin.firestore().collection("policias").doc(uid).get();
    return doc.exists;
}

async function isPoliceAdminUser(uid, tokenClaims = {}) {
    if (!uid) return false;
    if (tokenClaims?.admin === true || tokenClaims?.rol === "superadmin") {
        return true;
    }
    const email = String(tokenClaims?.email || "").trim().toLowerCase();
    if (email === SUPERADMIN_EMAIL && tokenClaims?.email_verified === true) {
        return true;
    }
    const doc = await admin.firestore().collection("policias").doc(uid).get();
    return doc.exists && doc.data()?.admin === true;
}

async function verifyBearerToken(req) {
    const authHeader = String(req.headers.authorization || "");
    if (!authHeader.startsWith("Bearer ")) {
        return null;
    }
    const token = authHeader.slice(7).trim();
    if (!token) return null;
    try {
        return await admin.auth().verifyIdToken(token);
    } catch {
        return null;
    }
}

function toStringDataMap(rawData = {}) {
    const out = {};
    for (const [key, value] of Object.entries(rawData)) {
        if (value !== undefined && value !== null) {
            out[key] = typeof value === "string" ? value : String(value);
        } else {
            out[key] = "";
        }
    }
    return out;
}

async function sendChunkedMulticast(tokens, baseMessage) {
    const chunkSize = 450;
    let totalSuccess = 0;
    let totalFailure = 0;
    const failedTokens = [];

    for (let i = 0; i < tokens.length; i += chunkSize) {
        const chunk = tokens.slice(i, i + chunkSize);
        const payload = {
            ...baseMessage,
            data: baseMessage.data ? toStringDataMap(baseMessage.data) : undefined,
            tokens: chunk,
        };
        const response = await admin.messaging().sendEachForMulticast(payload);
        totalSuccess += response.successCount;
        totalFailure += response.failureCount;
        if (response.failureCount > 0) {
            response.responses.forEach((resp, idx) => {
                if (!resp.success) {
                    failedTokens.push({
                        token: chunk[idx],
                        code: resp.error?.code || "unknown",
                        message: resp.error?.message || "Unknown FCM error",
                    });
                }
            });
        }
    }

    return {
        successCount: totalSuccess,
        failureCount: totalFailure,
        failedTokens,
    };
}

function isPermanentFcmError(errorCode) {
    return errorCode === "messaging/registration-token-not-registered" ||
        errorCode === "messaging/invalid-registration-token" ||
        errorCode === "messaging/invalid-argument" ||
        errorCode === "messaging/mismatched-credential";
}

function normalizeDeptKey(raw) {
    const base = String(raw || "")
        .trim()
        .toUpperCase()
        .replace(/Á/g, "A")
        .replace(/É/g, "E")
        .replace(/Í/g, "I")
        .replace(/Ó/g, "O")
        .replace(/Ú/g, "U")
        .replace(/Ñ/g, "N")
        .replace(/[^A-Z0-9]+/g, "_")
        .replace(/^_+|_+$/g, "");
    if (!base) return "";
    if (base === "CUZCO") return "CUSCO";
    if (base === "LIMA_METROPOLITANA" || base === "LIMA_PROVINCIAS" || base === "REGPOL_LIMA") {
        return "LIMA";
    }
    if (base === "PROVINCIA_CONSTITUCIONAL_DEL_CALLAO" || base === "PROV_CONST_DEL_CALLAO") {
        return "CALLAO";
    }
    return base;
}

function getLimaHour(now = new Date()) {
    try {
        const formatted = new Intl.DateTimeFormat("en-US", {
            timeZone: "America/Lima",
            hour: "numeric",
            hour12: false,
        }).format(now);
        const parsed = Number.parseInt(formatted, 10);
        if (!Number.isNaN(parsed)) return parsed % 24;
    } catch (_) {
        // Fallback UTC-5
    }
    return (now.getUTCHours() + 19) % 24;
}

function isQuietHoursInLima(now = new Date()) {
    const hour = getLimaHour(now);
    return hour >= 22 || hour < 7;
}

function formatUniqueUbicacion(data = {}) {
    const seen = new Set();
    const parts = [];
    for (const raw of [data.departamento, data.provincia, data.distrito]) {
        const clean = String(raw || "").trim();
        const key = normalizeDeptKey(clean);
        if (clean && key && !seen.has(key)) {
            seen.add(key);
            parts.push(clean);
        }
    }
    return parts.length > 0 ? parts.join(", ") : "Perú";
}

function shouldSendCitizenAlert(citizenData, {
    caseDepartamento,
    isAmber,
    eventType,
    inQuietHours = isQuietHoursInLima(),
}) {
    if (!citizenData || citizenData.notif_enabled === false) {
        return false;
    }
    const scope = String(citizenData.notif_scope || "my_department").trim().toLowerCase();
    if (scope === "muted") {
        return false;
    }
    const isCriticalAmber = Boolean(isAmber || eventType === "amber_alert");
    if (eventType === "case_found") {
        if (citizenData.notif_found === false) return false;
        if (scope === "amber_only" && !isAmber) return false;
        if (citizenData.notif_quiet_hours === true && inQuietHours) return false;
    } else if (isCriticalAmber) {
        if (citizenData.notif_amber === false && scope !== "amber_only") return false;
        return true;
    } else {
        if (scope === "amber_only") return false;
        if (citizenData.notif_quiet_hours === true && inQuietHours) return false;
    }

    if (scope === "all_peru") {
        return true;
    }
    const userDept = normalizeDeptKey(citizenData.departamento || "");
    const targetDept = normalizeDeptKey(caseDepartamento || "");
    if (!userDept || userDept === "TODOS" || userDept === "TODAS" || !targetDept) {
        return true;
    }
    return userDept === targetDept;
}

function isCaseFreshForPush(caseData, maxAgeDays = 21) {
    const rawDate = caseData?.fecha_desaparicion || caseData?.fechaDesaparicion;
    let parsedDate = null;
    if (rawDate && typeof rawDate.toDate === "function") {
        parsedDate = rawDate.toDate();
    } else if (typeof rawDate === "string" && rawDate.trim()) {
        const d = new Date(rawDate);
        if (!Number.isNaN(d.getTime())) parsedDate = d;
    }
    if (!parsedDate) return true;
    const ageMs = Date.now() - parsedDate.getTime();
    return ageMs <= maxAgeDays * 86400000;
}

async function collectNotificationRecipients({
    caseDepartamento = "",
    isAmber = false,
    eventType = "new_missing_person",
    includePolice = true,
}) {
    const [policiasSnapshot, ciudadanosSnapshot] = await Promise.all([
        includePolice ?
            admin.firestore().collection("policias").where("fcmToken", "!=", null).get() :
            Promise.resolve(null),
        admin.firestore().collection("ciudadanos").where("fcmToken", "!=", null).get(),
    ]);

    const tokenRefMap = new Map();
    let policeCount = 0;
    let citizenCount = 0;

    if (policiasSnapshot) {
        policiasSnapshot.forEach((doc) => {
            const pData = doc.data() || {};
            const token = typeof pData.fcmToken === "string" ? pData.fcmToken.trim() : "";
            if (token && !tokenRefMap.has(token)) {
                tokenRefMap.set(token, doc.ref);
                policeCount++;
            }
        });
    }

    ciudadanosSnapshot.forEach((doc) => {
        const cData = doc.data() || {};
        const token = typeof cData.fcmToken === "string" ? cData.fcmToken.trim() : "";
        if (!token) return;
        if (!shouldSendCitizenAlert(cData, {caseDepartamento, isAmber, eventType})) {
            return;
        }
        if (!tokenRefMap.has(token)) {
            tokenRefMap.set(token, doc.ref);
            citizenCount++;
        }
    });

    return {
        tokens: Array.from(tokenRefMap.keys()),
        tokenRefMap,
        policeCount,
        citizenCount,
    };
}

async function cleanupPermanentInvalidTokens(failedTokens, tokenRefMap) {
    if (!Array.isArray(failedTokens) || failedTokens.length === 0) return 0;
    const toDelete = failedTokens.filter((item) => isPermanentFcmError(item.code));
    if (toDelete.length === 0) return 0;

    const batch = admin.firestore().batch();
    let count = 0;
    for (const item of toDelete) {
        const ref = tokenRefMap.get(item.token);
        if (ref) {
            batch.update(ref, {fcmToken: admin.firestore.FieldValue.delete()});
            count++;
        }
    }
    if (count > 0) {
        await batch.commit();
        console.log("🧹 Tokens permanentemente inválidos limpiados:", count);
    }
    return count;
}

function buildCasePushPayload(missingPersonId, missingPersonData, {isAmber = false, eventType = "new_missing_person"} = {}) {
    const nombreCompleto = `${missingPersonData.nombres || ""} ${missingPersonData.apellidos || ""}`.trim() ||
        String(missingPersonData.nombre || "Persona Desaparecida").trim();
    const edad = missingPersonData.edad || "";
    const genero = missingPersonData.genero || "";
    const departamento = String(missingPersonData.departamento || "Perú").trim() || "Perú";
    const provincia = String(missingPersonData.provincia || "").trim();
    const distrito = String(missingPersonData.distrito || "").trim();
    const ubicacion = formatUniqueUbicacion({departamento, provincia, distrito});

    const casoFotoUrl = missingPersonData.foto_url || missingPersonData.photoUrl || "";
    const isFound = eventType === "case_found";

    let title = `🆘 Desaparecido en ${departamento}`;
    let body = `👤 ${nombreCompleto}${edad ? ` (${edad} años)` : ""}\n📍 ${ubicacion}\nToca para abrir su ficha completa y difundir.`;
    let androidChannel = "missing_person_alerts";
    let accentColor = "#FF6B35";

    if (isFound) {
        title = `💚 Localizado en ${departamento}`;
        body = `✅ ${nombreCompleto} (${ubicacion}) fue reportado como ubicado. Gracias por ayudar a difundir.`;
        androidChannel = "case_found_updates";
        accentColor = "#059669";
    } else if (isAmber) {
        title = `🚨 ALERTA AMBER · ${departamento}`;
        body = `🆘 ${nombreCompleto}${edad ? ` (${edad} años)` : ""} · 📍 ${ubicacion}\nCaso prioritario. Toca para ver la ficha oficial.`;
        androidChannel = "amber_critical_alerts";
        accentColor = "#C62828";
    }

    const ahora = new Date();
    const fechaHora = ahora.toLocaleString("es-PE", {
        timeZone: "America/Lima",
        day: "2-digit",
        month: "2-digit",
        year: "numeric",
        hour: "2-digit",
        minute: "2-digit",
    });

    return {
        notification: {
            title,
            body,
            imageUrl: casoFotoUrl || null,
        },
        data: {
            missingPersonId,
            type: eventType,
            isAmber: String(isAmber),
            tipo_alerta: isAmber ? "AMBER" : String(missingPersonData.tipo_alerta || "DESAPARECIDO"),
            nombreCompleto,
            nombres: missingPersonData.nombres || "",
            apellidos: missingPersonData.apellidos || "",
            edad: String(edad),
            genero: String(genero),
            departamento,
            provincia,
            distrito,
            ubicacion,
            fechaNotificacion: fechaHora,
            photoUrl: casoFotoUrl,
        },
        android: {
            notification: {
                icon: "ic_stat_alerta",
                color: accentColor,
                channelId: androidChannel,
                priority: isFound ? "default" : "high",
                defaultSound: true,
                defaultVibrateTimings: !isFound,
                tag: `case_${missingPersonId}`,
                clickAction: "FLUTTER_NOTIFICATION_CLICK",
            },
            priority: isFound ? "normal" : "high",
            ttl: isFound ? 43200000 : 86400000,
        },
        apns: {
            payload: {
                aps: {
                    alert: {title, body},
                    badge: 1,
                    sound: "default",
                    category: isFound ? "FOUND_CASE_CATEGORY" : "MISSING_PERSON_CATEGORY",
                    threadId: androidChannel,
                    interruptionLevel: isFound ? "active" : "timeSensitive",
                },
            },
            headers: {
                "apns-priority": isFound ? "5" : "10",
                "apns-push-type": "alert",
            },
        },
        webpush: {
            notification: {
                title,
                body,
                icon: "/icons/Icon-192.png",
                badge: "/favicon.png",
                image: casoFotoUrl || undefined,
                tag: `case_${missingPersonId}`,
                requireInteraction: !isFound,
                actions: [{action: "open_case", title: "🔍 Ver Ficha"}],
            },
            fcmOptions: {link: `/?caso=${encodeURIComponent(missingPersonId)}`},
        },
    };
}

function buildDepartmentBatchPushPayload(scopeLabel, casesList, {isNational = false} = {}) {
    const count = casesList.length;
    const primaryCase = casesList[0] || {};
    const primaryId = String(primaryCase.id || "").trim();
    const deptName = String(scopeLabel || primaryCase.departamento || "Perú").trim() || "Perú";
    const previewNames = casesList
        .slice(0, 3)
        .map((item) => {
            const fullName = String(item.nombreCompleto || item.nombre || "Caso").trim();
            const deptTag = isNational && item.departamento ? ` (${item.departamento})` : "";
            return `${fullName}${deptTag}`;
        })
        .join(", ");
    const remaining = count > 3 ? ` y ${count - 3} más` : "";
    const hasAmber = casesList.some((item) => item.isAmber === true);

    const title = isNational ?
        `🆘 ${count} nuevas alertas publicadas hoy` :
        `🆘 ${count} casos nuevos en ${deptName}`;
    const body = `${previewNames}${remaining}. Toca para revisar los casos recientes.`;
    const tagKey = isNational ? "batch_peru" : `batch_${normalizeDeptKey(deptName) || "peru"}`;

    return {
        notification: {title, body},
        data: {
            type: "batch_missing_summary",
            missingPersonId: primaryId,
            departamento: isNational ? "" : deptName,
            batchCount: String(count),
            isAmber: String(hasAmber),
        },
        android: {
            notification: {
                icon: "ic_stat_alerta",
                color: hasAmber ? "#C62828" : "#D3AE68",
                channelId: "missing_person_alerts",
                priority: "high",
                tag: tagKey,
                clickAction: "FLUTTER_NOTIFICATION_CLICK",
            },
            priority: "high",
            ttl: 43200000,
        },
        apns: {
            payload: {
                aps: {
                    alert: {title, body},
                    badge: 1,
                    sound: "default",
                    threadId: "missing_person_alerts",
                    interruptionLevel: "active",
                },
            },
        },
        webpush: {
            notification: {
                title,
                body,
                icon: "/icons/Icon-192.png",
                badge: "/favicon.png",
                tag: tagKey,
                actions: [{action: "open_case", title: "👁️ Ver Casos"}],
            },
            fcmOptions: {
                link: primaryId ? `/?caso=${encodeURIComponent(primaryId)}` : "/",
            },
        },
    };
}

async function dispatchDepartmentGroupedSyncAlerts(syncedCases) {
    if (!Array.isArray(syncedCases) || syncedCases.length === 0) {
        return {sent: 0, departments: 0};
    }

    const freshCases = syncedCases.filter((item) => {
        if (!item || !item.id) return false;
        const data = item.data || item;
        return isCaseFreshForPush(data, 21);
    });
    if (freshCases.length === 0) {
        return {sent: 0, departments: 0};
    }

    const normalizedCases = freshCases.map((item) => {
        const data = item.data || item;
        const nombreCompleto = `${data.nombres || ""} ${data.apellidos || ""}`.trim() ||
            String(data.nombreCompleto || data.nombre || "Persona Desaparecida").trim();
        const dept = String(data.departamento || "PERÚ").trim().toUpperCase();
        const isAmber = item.isAmber === true ||
            String(data.tipo_alerta || "").trim().toUpperCase() === "AMBER";
        return {
            id: String(item.id).trim(),
            data,
            nombreCompleto,
            departamento: dept,
            deptKey: normalizeDeptKey(dept) || "PERU",
            isAmber,
        };
    });

    const deptGroups = new Map();
    for (const c of normalizedCases) {
        if (!deptGroups.has(c.deptKey)) {
            deptGroups.set(c.deptKey, {deptName: c.departamento, cases: []});
        }
        deptGroups.get(c.deptKey).cases.push(c);
    }

    const inQuietHours = isQuietHoursInLima();
    const [policiasSnap, ciudadanosSnap] = await Promise.all([
        admin.firestore().collection("policias").where("fcmToken", "!=", null).get(),
        admin.firestore().collection("ciudadanos").where("fcmToken", "!=", null).get(),
    ]);

    const nationalTokenRefs = new Map();
    const deptTokenRefs = new Map();
    for (const deptKey of deptGroups.keys()) {
        deptTokenRefs.set(deptKey, new Map());
    }

    policiasSnap.forEach((doc) => {
        const pData = doc.data() || {};
        const token = typeof pData.fcmToken === "string" ? pData.fcmToken.trim() : "";
        if (!token) return;
        const pDeptKey = normalizeDeptKey(pData.departamento || "");
        if (pDeptKey && deptTokenRefs.has(pDeptKey)) {
            deptTokenRefs.get(pDeptKey).set(token, doc.ref);
        } else if (!pDeptKey || pDeptKey === "TODOS" || pDeptKey === "TODAS") {
            nationalTokenRefs.set(token, doc.ref);
        }
    });

    ciudadanosSnap.forEach((doc) => {
        const cData = doc.data() || {};
        const token = typeof cData.fcmToken === "string" ? cData.fcmToken.trim() : "";
        if (!token || cData.notif_enabled === false) return;
        const scope = String(cData.notif_scope || "my_department").trim().toLowerCase();
        if (scope === "muted" || scope === "amber_only") return;
        if (cData.notif_quiet_hours === true && inQuietHours) return;

        if (scope === "all_peru") {
            nationalTokenRefs.set(token, doc.ref);
            return;
        }

        const userDeptKey = normalizeDeptKey(cData.departamento || "");
        if (!userDeptKey || userDeptKey === "TODOS" || userDeptKey === "TODAS") {
            nationalTokenRefs.set(token, doc.ref);
        } else if (deptTokenRefs.has(userDeptKey)) {
            deptTokenRefs.get(userDeptKey).set(token, doc.ref);
        }
    });

    let totalSuccess = 0;

    for (const [deptKey, group] of deptGroups.entries()) {
        const refMap = deptTokenRefs.get(deptKey);
        if (!refMap || refMap.size === 0) continue;
        const tokens = Array.from(refMap.keys());
        const msg = group.cases.length === 1 ?
            buildCasePushPayload(group.cases[0].id, group.cases[0].data, {
                isAmber: group.cases[0].isAmber,
                eventType: group.cases[0].isAmber ? "amber_alert" : "new_missing_person",
            }) :
            buildDepartmentBatchPushPayload(group.deptName, group.cases, {isNational: false});

        const resp = await sendChunkedMulticast(tokens, msg);
        totalSuccess += resp.successCount;
        if (resp.failureCount > 0) {
            await cleanupPermanentInvalidTokens(resp.failedTokens, refMap);
        }
    }

    if (nationalTokenRefs.size > 0) {
        const tokens = Array.from(nationalTokenRefs.keys());
        const msg = normalizedCases.length === 1 ?
            buildCasePushPayload(normalizedCases[0].id, normalizedCases[0].data, {
                isAmber: normalizedCases[0].isAmber,
                eventType: normalizedCases[0].isAmber ? "amber_alert" : "new_missing_person",
            }) :
            buildDepartmentBatchPushPayload("Perú", normalizedCases, {isNational: true});

        const resp = await sendChunkedMulticast(tokens, msg);
        totalSuccess += resp.successCount;
        if (resp.failureCount > 0) {
            await cleanupPermanentInvalidTokens(resp.failedTokens, nationalTokenRefs);
        }
    }

    return {sent: totalSuccess, departments: deptGroups.size};
}

// Función que se ejecuta cuando se crea un nuevo comentario
exports.sendCommentNotification = onDocumentCreated(
    "desaparecidos/{missingPersonId}/comments/{commentId}",
    async (event) => {
        try {
            console.log("🚀 Iniciando envío de notificación para nuevo comentario");

            const commentData = event.data.data();
            const missingPersonId = event.params.missingPersonId;
            const commentId = event.params.commentId;

            const missingPersonDoc = await admin.firestore()
                .collection("desaparecidos")
                .doc(missingPersonId)
                .get();

            if (!missingPersonDoc.exists) {
                return null;
            }

            const missingPersonData = missingPersonDoc.data() || {};
            const departamento = missingPersonData.departamento || "";
            if (!departamento) {
                return null;
            }

            const policiasSnapshot = await admin.firestore()
                .collection("policias")
                .where("departamento", "==", departamento)
                .where("fcmToken", "!=", null)
                .get();

            if (policiasSnapshot.empty) {
                return null;
            }

            const tokenRefMap = new Map();
            policiasSnapshot.forEach((doc) => {
                const pData = doc.data() || {};
                const token = typeof pData.fcmToken === "string" ? pData.fcmToken.trim() : "";
                if (token && !tokenRefMap.has(token)) {
                    tokenRefMap.set(token, doc.ref);
                }
            });
            const tokens = Array.from(tokenRefMap.keys());
            if (tokens.length === 0) return null;

            const nombreCompleto = `${missingPersonData.nombres || ""} ${missingPersonData.apellidos || ""}`.trim();
            const maskedPhone = maskPhone(commentData.phoneNumber || "");
            const comentarioTexto = commentData.text || "Nueva pista registrada";
            const ubicacion = commentData.location || "Ubicación no especificada";

            const fechaHora = new Date().toLocaleString("es-PE", {
                timeZone: "America/Lima",
                day: "2-digit",
                month: "2-digit",
                year: "numeric",
                hour: "2-digit",
                minute: "2-digit",
            });

            const textoTruncado = comentarioTexto.length > 60 ?
                comentarioTexto.substring(0, 60) + "..." :
                comentarioTexto;

            const casoFotoUrl = missingPersonData.foto_url || missingPersonData.photoUrl || "";
            const baseMessage = {
                notification: {
                    title: "💬 NUEVA PISTA REGISTRADA",
                    body: `👤 ${nombreCompleto}\n📱 ${maskedPhone}\n💬 "${textoTruncado}"`,
                    imageUrl: casoFotoUrl || null,
                },
                data: {
                    missingPersonId,
                    commentId,
                    type: "comment",
                    departamento,
                    nombreCompleto,
                    maskedPhone,
                    comentarioCompleto: comentarioTexto,
                    ubicacion,
                    fechaHora,
                    photoUrl: casoFotoUrl,
                    edad: missingPersonData.edad?.toString() || "",
                    genero: missingPersonData.genero || "",
                },
                android: {
                    notification: {
                        icon: "ic_stat_alerta",
                        color: "#D32F2F",
                        channelId: "police_notifications",
                        priority: "high",
                        defaultSound: true,
                        defaultVibrateTimings: true,
                        tag: `comment_${missingPersonId}`,
                        clickAction: "FLUTTER_NOTIFICATION_CLICK",
                    },
                    priority: "high",
                    ttl: 3600000,
                },
                apns: {
                    payload: {
                        aps: {
                            alert: {
                                title: "💬 NUEVA PISTA REGISTRADA",
                                subtitle: `Caso: ${nombreCompleto}`,
                                body: `📱 ${maskedPhone}: "${textoTruncado}"`,
                            },
                            badge: 1,
                            sound: "default",
                            category: "COMMENT_CATEGORY",
                            threadId: `case_${missingPersonId}`,
                            interruptionLevel: "timeSensitive",
                        },
                    },
                    headers: {
                        "apns-priority": "10",
                        "apns-push-type": "alert",
                    },
                },
                webpush: {
                    notification: {
                        title: "💬 NUEVA PISTA REGISTRADA",
                        body: `${nombreCompleto}: "${textoTruncado}"`,
                        icon: "/icons/Icon-192.png",
                        badge: "/favicon.png",
                        image: casoFotoUrl || undefined,
                        tag: `comment_${missingPersonId}`,
                        requireInteraction: true,
                        actions: [{action: "open_case", title: "🚨 Ver Pista"}],
                    },
                    fcmOptions: {link: `/?caso=${encodeURIComponent(missingPersonId)}`},
                },
            };

            const response = await sendChunkedMulticast(tokens, baseMessage);
            if (response.failureCount > 0) {
                await cleanupPermanentInvalidTokens(response.failedTokens, tokenRefMap);
            }

            return {
                success: true,
                tokensEnviados: tokens.length,
                exitosos: response.successCount,
                fallidos: response.failureCount,
            };
        } catch (error) {
            console.error("❌ Error enviando notificación:", error);
            throw error;
        }
    }
);

// Función para limpiar tokens FCM inválidos
exports.cleanupInvalidTokens = onSchedule("every 24 hours", async (event) => {
    console.log("🧹 Iniciando limpieza de tokens FCM inválidos");
    
    try {
        const policiasWithTokens = await admin.firestore()
            .collection("policias")
            .where("fcmToken", "!=", null)
            .get();
        
        const batch = admin.firestore().batch();
        let tokensLimpiados = 0;
        
        policiasWithTokens.forEach((doc) => {
            const policiaData = doc.data();
            const token = policiaData.fcmToken;
            
            if (!token || typeof token !== "string" || token.trim().length === 0) {
                batch.update(doc.ref, {
                    fcmToken: admin.firestore.FieldValue.delete(),
                });
                tokensLimpiados++;
            }
        });
        
        if (tokensLimpiados > 0) {
            await batch.commit();
            console.log("🧹 Tokens limpiados:", tokensLimpiados);
        } else {
            console.log("✅ No hay tokens para limpiar");
        }
        
        return {tokensLimpiados: tokensLimpiados};
    } catch (error) {
        console.error("❌ Error en limpieza de tokens:", error);
        throw error;
    }
});

// Notificar cuando se registra un nuevo desaparecido (con filtrado de alcance y anti-rafaga)
exports.sendNewMissingPersonNotification = onDocumentCreated(
    "desaparecidos/{missingPersonId}",
    async (event) => {
        try {
            const missingPersonData = event.data?.data() || {};
            const missingPersonId = event.params.missingPersonId;

            if (missingPersonData.suppress_individual_push === true) {
                console.log(`⏭️ [PUSH] Omitiendo envío individual de lote para ${missingPersonId}`);
                return null;
            }
            if (String(missingPersonData.estado || "activo").toLowerCase() !== "activo") {
                return null;
            }
            const origenUpper = String(missingPersonData.origen_datos || "").toUpperCase();
            const isAutomatedSync =
                origenUpper.includes("SYNC") ||
                origenUpper.includes("MOTOR") ||
                origenUpper.includes("PORTAL") ||
                origenUpper.includes("HISTORICO");
            if (isAutomatedSync && !isCaseFreshForPush(missingPersonData, 21)) {
                console.log(`⏭️ [PUSH] Caso histórico antiguo omitido (${missingPersonId})`);
                return null;
            }

            const isAmber = String(missingPersonData.tipo_alerta || "").toUpperCase() === "AMBER";
            const departamento = missingPersonData.departamento || "";
            const eventType = isAmber ? "amber_alert" : "new_missing_person";

            const {tokens, tokenRefMap, policeCount, citizenCount} =
                await collectNotificationRecipients({
                    caseDepartamento: departamento,
                    isAmber,
                    eventType,
                    includePolice: true,
                });

            if (tokens.length === 0) return null;

            const baseMessage = buildCasePushPayload(missingPersonId, missingPersonData, {
                isAmber,
                eventType,
            });
            const response = await sendChunkedMulticast(tokens, baseMessage);
            if (response.failureCount > 0) {
                await cleanupPermanentInvalidTokens(response.failedTokens, tokenRefMap);
            }

            const nombreCompleto = `${missingPersonData.nombres || ""} ${missingPersonData.apellidos || ""}`.trim();
            await admin.firestore().collection("notification_stats").add({
                type: eventType,
                missingPersonId,
                nombreCompleto,
                totalEnviados: tokens.length,
                exitosos: response.successCount,
                fallidos: response.failureCount,
                policias: policeCount,
                ciudadanos: citizenCount,
                timestamp: admin.firestore.FieldValue.serverTimestamp(),
                departamento,
            });

            return {
                success: true,
                totalEnviados: tokens.length,
                exitosos: response.successCount,
                fallidos: response.failureCount,
            };
        } catch (error) {
            console.error("❌ Error enviando notificación de nueva persona desaparecida:", error);
            throw error;
        }
    },
);

// Notificar promociones a Alerta AMBER o casos resueltos individuales
exports.sendCaseStatusChangeNotification = onDocumentUpdated(
    "desaparecidos/{missingPersonId}",
    async (event) => {
        try {
            const before = event.data?.before?.data() || {};
            const after = event.data?.after?.data() || {};
            const missingPersonId = event.params.missingPersonId;

            const beforeEstado = String(before.estado || "activo").trim().toLowerCase();
            const afterEstado = String(after.estado || "activo").trim().toLowerCase();
            const beforeAmber = String(before.tipo_alerta || "").trim().toUpperCase() === "AMBER";
            const afterAmber = String(after.tipo_alerta || "").trim().toUpperCase() === "AMBER";

            let eventType = null;
            let isAmber = false;
            if (!beforeAmber && afterAmber && afterEstado === "activo" && after.suppress_individual_push !== true) {
                eventType = "amber_alert";
                isAmber = true;
            } else if (beforeEstado === "activo" && afterEstado === "encontrado" && after.suppress_status_push !== true) {
                eventType = "case_found";
                isAmber = beforeAmber;
            } else {
                return null;
            }

            const {tokens, tokenRefMap} = await collectNotificationRecipients({
                caseDepartamento: after.departamento || "",
                isAmber,
                eventType,
                includePolice: false,
            });
            if (tokens.length === 0) return null;

            const baseMessage = buildCasePushPayload(missingPersonId, after, {isAmber, eventType});
            const response = await sendChunkedMulticast(tokens, baseMessage);
            if (response.failureCount > 0) {
                await cleanupPermanentInvalidTokens(response.failedTokens, tokenRefMap);
            }
            return {success: true, type: eventType, exitosos: response.successCount};
        } catch (error) {
            console.error("❌ Error enviando notificación de cambio de estado:", error);
            return null;
        }
    },
);

/**
 * =============================================================================
 * MOTOR DE SINCRONIZACIÓN REAL PNP — TRIPLE CAPA (Capa 1: Cloud Function)
 * =============================================================================
 * Consulta la API JSON del portal oficial de la PNP, compara contra Firestore,
 * ingesta casos nuevos con fotos en Storage, y transiciona ubicados.
 * =============================================================================
 */

const PNP_API_URL = "https://desaparecidosenperu.policia.gob.pe/Desaparecidos/Buscar";
const PNP_HEADERS = {
    "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36",
    "Content-Type": "application/x-www-form-urlencoded; charset=UTF-8",
    "X-Requested-With": "XMLHttpRequest",
};

const STORAGE_BUCKET_NAME = "alerta-desaparecidos-pnp.firebasestorage.app";

const DEPARTAMENTOS_MAP = {
    "AMAZONAS": "AMAZONAS", "ANCASH": "ÁNCASH", "ÁNCASH": "ÁNCASH",
    "APURIMAC": "APURÍMAC", "APURÍMAC": "APURÍMAC", "AREQUIPA": "AREQUIPA",
    "AYACUCHO": "AYACUCHO", "CAJAMARCA": "CAJAMARCA", "CALLAO": "CALLAO",
    "CUSCO": "CUSCO", "CUZCO": "CUSCO", "HUANCAVELICA": "HUANCAVELICA",
    "HUANUCO": "HUÁNUCO", "HUÁNUCO": "HUÁNUCO", "ICA": "ICA",
    "JUNIN": "JUNÍN", "JUNÍN": "JUNÍN", "LA LIBERTAD": "LA LIBERTAD",
    "LAMBAYEQUE": "LAMBAYEQUE", "LIMA": "LIMA", "LORETO": "LORETO",
    "MADRE DE DIOS": "MADRE DE DIOS", "MOQUEGUA": "MOQUEGUA", "PASCO": "PASCO",
    "PIURA": "PIURA", "PUNO": "PUNO", "SAN MARTIN": "SAN MARTÍN",
    "SAN MARTÍN": "SAN MARTÍN", "TACNA": "TACNA", "TUMBES": "TUMBES", "UCAYALI": "UCAYALI",
};

const FEMALE_NAMES = new Set([
    "MARIA", "MARÍA", "ANA", "LUZ", "FLOR", "ROSA", "CARMEN", "PILAR", "MILAGROS",
    "SOFIA", "SOFÍA", "VALERIA", "CAMILA", "KAMILA", "LUCERO", "LUCERITO", "XIOMARA", "GENESIS",
    "MARIELA", "ANTONELLA", "MELISSA", "DAYANA", "STEFANY", "STEPHANY", "ESTEFANY",
    "KATHERINE", "KATHERIN", "CINTHIA", "CYNTHIA", "WENDY", "LESLIE", "LESLY", "DEYSI", "DAISY", "DAYSI",
    "KEYLA", "KIARA", "BRIANA", "BRIANNA", "BRISSA", "ALISON", "ALISSON", "NATHALY", "NATALY", "NATALIA",
    "NAYELI", "NAYELY", "CIELO", "ARACELLY", "ARACELY", "SCARLETT", "SCARLET", "LUANA", "LUCIANA",
    "LIZ", "LIZETH", "LISETH", "YULISSA", "YULISA", "NICOLE", "NICOLL", "KAREN",
    "SHIRLEY", "EVELYN", "JAZMIN", "YASMIN", "DOMENICA", "ASTRID", "BIANCA", "DANNA",
    "EMILY", "FIORELLA", "GIANNA", "GRECIA", "INGRID", "ITXEL", "LIA", "MIA",
    "ROMINA", "SAMANTHA", "VALENTINA", "ZULEMA", "ALEXANDRA", "BRITANY", "BRITHANY",
    "BRITTHANY", "HEIDY", "HEYDI", "JHOSELYN", "JOCELYN", "KIMBERLY", "MARYORI",
    "MAYRA", "MAYTE", "MELANY", "MISHELL", "NAHOMI", "NAOMI", "SHEILA", "YADHIRA",
    "YAMILE", "YAMILET", "YAMILETH", "YOBANA", "JENIFER", "JENNIFER", "ZOE", "SUSANA",
    "LEONOR", "MABEL", "MARY", "MERI", "FORTUNATA", "MARGARITA", "VIVIAN", "MARISA",
    "ESTRELLA", "ROXANA", "ROXANNA", "ZENAIDA", "FELICITA", "FELICITAS", "RUBI", "RUBÍ",
    "ESMERALDA", "BRENDA", "LADY", "ANNEL", "YANELY", "CRHIS", "JACKELINE", "DAMARIS",
    "TAMIKO", "DARLYNNE", "IVONNE", "MARINEZ", "YAMILI", "NINOSKA", "PALOMA", "SAMIRA",
    "DAYRA", "YURELI", "URPI", "SAYARUMI", "MAYARA", "MARYTRINY", "DANELY", "AYLIN",
    "JHAMELIN", "CESIA", "SHUEMIT", "JAKELIN", "NAYSER", "RAYCHEL", "GINYER", "ANGELI",
    "GUISELA", "JANNY", "ANAGABRIELA", "ANACLO", "MARGOLITH", "HANET", "ISABET",
    "ANGHELA", "YERALDIN", "SHANTALL", "GAELA", "RAYSHEEL", "HAYLEY", "CONNIE",
    "BRIANY", "YANDHY", "MAYLEYDY", "NATIVIDAD", "CLARA", "YURICA", "SHARON", "BETZABE",
    "GRETHEL", "KEYLI", "KAORI", "KIOMARA", "KASANDRA", "KASSANDRA", "CANDY", "CRISTEL",
    "SONALY", "MAYUMI", "CLEVIA", "ELISA", "YANIRA", "FERNANDITA", "TALITA", "SARAY",
    "NICOL", "DARCY", "MIRLEY", "GUADALUPE", "ANGELICA", "ANGÉLICA", "GLADYS", "BEATRIZ",
    "ROCIO", "ROCÍO", "ROSARIO", "MERCEDES", "RUTH", "MIRIAM", "JUDITH", "BELEN", "BELÉN",
    "INES", "INÉS", "CONSUELO", "MARIBEL", "CELINDA", "ALBERTA", "GOENITH", "YONSHU",
    "BRIGITTE", "BRIGITH", "BRIGHIT", "BRIGGITTE", "MARICIELO", "ALLISON", "ALYSON",
    "MAYLI", "JAMILET", "MAYLEN", "CARITO", "NIKOL", "ANGIE", "NAGGELY", "YOMAIRA",
    "LIZBETH", "LISBETH", "DAIANA", "KAHORI", "NICOLLE", "KIMBERLEY", "DAFNE", "CAROLAY", "SHERINEE",
    "MILENA", "NAYUMI", "TATIANA", "SAORI", "ASHLEY", "MARITERE", "ESTESSY", "YASSIRA",
    "YOSELIN", "ROSLI", "ROSIO", "LEYSI", "LUZMELI", "FABIANA", "ANGELINA", "ANAMILE",
    "ANTUANED", "JHASUMY", "ALESHKA", "LUISANGELIS", "JOANNE", "IBET", "KATERYN",
    "ZAIRA", "HAYNIE", "ALMENDRA", "JANNIRETH", "AMARIS", "AYELIN", "NAIROM", "JOSEANNY",
    "ANAHI", "ANAHÍ", "LUCIA", "LUCÍA", "MANUELA", "PAULINA", "FATIMA", "FÁTIMA", "ALEJANDRA",
]);

const MALE_NAMES = new Set([
    "CARLOS", "JUAN", "JOSE", "JOSÉ", "JORGE", "LUIS", "MIGUEL", "ANGEL", "ÁNGEL",
    "VICTOR", "VÍCTOR", "PEDRO", "MANUEL", "CESAR", "CÉSAR", "JESUS", "JESÚS",
    "DAVID", "DANIEL", "DIEGO", "RAFAEL", "GABRIEL", "OSCAR", "ÓSCAR", "JAVIER",
    "CRISTIAN", "CHRISTIAN", "CRISTHIAN", "ALEX", "ALEXANDER", "JHON", "EDGAR", "EDWIN", "WALTER",
    "RICARDO", "ROBERTO", "MARCOS", "SERGIO", "RODRIGO", "ALONSO", "SEBASTIAN",
    "SEBASTIÁN", "LEONARDO", "ALEJANDRO", "ANTHONY", "PIERO", "FABRIZIO", "MATHIAS",
    "MATIAS", "THIAGO", "TIAGO", "LIAM", "DYLAN", "GAEL", "LUCAS", "MATEO",
    "JOAQUIN", "JOAQUÍN", "NICOLAS", "NICOLÁS", "BRUNO", "FELIPE", "GONZALO",
    "JULIO", "MARIO", "MARTIN", "MARTÍN", "PABLO", "RAUL", "RAÚL", "RUBEN",
    "RUBÉN", "SAMUEL", "TOMAS", "TOMÁS", "HECTOR", "HÉCTOR", "HUGO", "FELIX",
    "FÉLIX", "ANDRES", "ANDRÉS", "ANTONIO", "EDUARDO", "EMILIO", "ENRIQUE",
    "FERNANDO", "FRANCISCO", "GERARDO", "GUILLERMO", "GUSTAVO", "SANTIAGO", "KEVIN",
    "BRYAN", "BRAYAN", "JOSUE", "JOSUÉ", "BRANDON", "WILLIAM", "YVAN", "ALAIN",
    "JOSIAS", "JOAS", "DANY", "DANNY", "ABAD", "OSTHIN", "GIOVANNY", "YOVANY",
    "EFRAIN", "EFRAÍN", "FRANK", "FRANKLIN", "SIMEON", "SIMEÓN", "GERMAN", "GERMÁN",
    "AGUSTIN", "AGUSTÍN", "ABDULLAH", "CLODOALDO", "EUGENIO", "MELCHOR",
]);

const COMMON_SURNAMES = new Set([
    "QUISPE", "MAMANI", "HUAMAN", "FLORES", "SANCHEZ", "GOMEZ", "CHAVEZ", "DIAZ",
    "GARCIA", "ROJAS", "MENDOZA", "TORRES", "CASTILLO", "RAMOS", "ESPINOZA", "LOPEZ",
    "VASQUEZ", "PEREZ", "GONZALES", "MORALES", "GUTIERREZ", "CONDORI", "ROMERO",
    "VARGAS", "CASTRO", "RIVERA", "ALVAREZ", "HERRERA", "MEDINA", "SILVA", "MEJIA",
    "SALAZAR", "ORTIZ", "GUZMAN", "SOTO", "PAREDES", "CRUZ", "DELGADO", "PEÑA",
    "SANTOS", "REYES", "HORNA", "MERA", "MOREY", "TOWELL", "CURI", "LLALLA",
    "SALIK", "ALLAUJA", "IPUSHIMA", "TUIRIMA", "OLVEA", "SAHUARICO", "APONTE",
    "CUERVA", "QUIROGA", "LLAJARUNA", "CULLA", "MAURICIO", "PATIACHI", "TAKORI",
]);

/**
 * Determina el sexo a partir del nombre completo con alta precisión.
 */
function determineSexo(fullName, category = "", sexoOficial = "") {
    if (fullName) {
        const tokens = fullName.split(/\s+/).filter((t) => t.length > 1).map((t) => t.toUpperCase());
        const nonSurnames = tokens.filter((t) => !COMMON_SURNAMES.has(t));
        const candidates = nonSurnames.length > 0 ? nonSurnames : tokens;

        const fem = candidates.filter((t) => FEMALE_NAMES.has(t));
        const male = candidates.filter((t) => MALE_NAMES.has(t));

        if (fem.length > 0 && male.length === 0) return "FEMENINO";
        if (male.length > 0 && fem.length === 0) return "MASCULINO";
        if (fem.length > 0 && male.length > 0) {
            for (const t of candidates) {
                if (FEMALE_NAMES.has(t)) return "FEMENINO";
                if (MALE_NAMES.has(t)) return "MASCULINO";
            }
        }
    }

    if (sexoOficial === "FEMENINO" || sexoOficial === "MASCULINO") {
        return sexoOficial;
    }

    if (fullName) {
        const tokens = fullName.split(/\s+/).filter((t) => t.length > 1).map((t) => t.toUpperCase());
        const nonSurnames = tokens.filter((t) => !COMMON_SURNAMES.has(t));
        const candidates = nonSurnames.length > 0 ? nonSurnames : tokens;
        if (candidates.length > 0) {
            const first = candidates[0];
            if (first === "JOSHUA" || first === "SASHA" || first === "LUKA") return "MASCULINO";
            if (first.endsWith("ITH") || first.endsWith("ETH") || first.endsWith("INA") || first.endsWith("ELA") || first.endsWith("ITA")) return "FEMENINO";
            if (first.endsWith("A")) return "FEMENINO";
            if (first.endsWith("O") || first.endsWith("OR") || first.endsWith("ON") || first.endsWith("AN") || first.endsWith("EL") || first.endsWith("ER") || first.endsWith("OS")) return "MASCULINO";
        }
    }

    if (category && category.includes("MUJER")) return "FEMENINO";
    return "MASCULINO";
}

const CANONICAL_DEPARTAMENTOS = [
    "AMAZONAS", "ÁNCASH", "APURÍMAC", "AREQUIPA", "AYACUCHO", "CAJAMARCA",
    "CALLAO", "CUSCO", "HUANCAVELICA", "HUÁNUCO", "ICA", "JUNÍN",
    "LA LIBERTAD", "LAMBAYEQUE", "LIMA", "LORETO", "MADRE DE DIOS", "MOQUEGUA",
    "PASCO", "PIURA", "PUNO", "SAN MARTÍN", "TACNA", "TUMBES", "UCAYALI",
];

/**
 * Normaliza el departamento extraído del lugar del hecho a las 25 jurisdicciones canónicas.
 */
function normalizeDepartment(raw) {
    if (!raw) return "LIMA";
    const clean = String(raw)
        .trim()
        .toUpperCase()
        .normalize("NFD")
        .replace(/[\u0300-\u036f]/g, "");
    if (clean.includes("CALLAO")) return "CALLAO";
    if (clean.startsWith("LIMA")) return "LIMA";
    for (const [k, v] of Object.entries(DEPARTAMENTOS_MAP)) {
        const kNoAccent = k.normalize("NFD").replace(/[\u0300-\u036f]/g, "");
        if (kNoAccent === clean || clean.includes(kNoAccent)) return v;
    }
    return clean;
}

function toTimestampMillis(val) {
    if (!val) return 0;
    if (typeof val.toDate === "function") return val.toDate().getTime();
    if (val instanceof Date) return val.getTime();
    if (typeof val === "number" && Number.isFinite(val)) return val;
    if (typeof val === "string") {
        const parsed = Date.parse(val);
        return Number.isFinite(parsed) ? parsed : 0;
    }
    return 0;
}

/**
 * Consolida estadísticas reales por cada uno de los 24 departamentos + Callao
 * desde la colección `desaparecidos` y publica `system_status/estadisticas_departamentos`.
 */
async function computeAndPublishDepartmentStats() {
    const snap = await admin.firestore()
        .collection("desaparecidos")
        .select(
            "departamento",
            "estado",
            "tipo_alerta",
            "fecha_desaparicion",
            "fecha_encontrado",
            "fecha_aparicion",
            "fecha_creacion",
            "fecha_actualizacion",
        )
        .get();

    const nowMs = Date.now();
    const limaNow = new Date(nowMs - 5 * 3600000);
    const anioActual = limaNow.getUTCFullYear();
    const yearStartMs = Date.UTC(anioActual, 0, 1, 5, 0, 0);
    const recent7dCutoff = nowMs - 7 * 86400000;

    const departamentos = {};
    for (const dep of CANONICAL_DEPARTAMENTOS) {
        departamentos[dep] = {
            activos: 0,
            ubicados_2026: 0,
            ubicados_anio: 0,
            ubicados_total: 0,
            amber_activos: 0,
            nuevos_7d: 0,
        };
    }

    snap.forEach((doc) => {
        const d = doc.data() || {};
        const depKey = normalizeDepartment(d.departamento);
        if (!departamentos[depKey]) {
            departamentos[depKey] = {
                activos: 0,
                ubicados_2026: 0,
                ubicados_anio: 0,
                ubicados_total: 0,
                amber_activos: 0,
                nuevos_7d: 0,
            };
        }
        const bucket = departamentos[depKey];
        const estado = String(d.estado || "activo").trim().toLowerCase();
        const isAmber = String(d.tipo_alerta || "").trim().toUpperCase() === "AMBER";

        if (estado === "encontrado") {
            bucket.ubicados_total += 1;
            const foundMs =
                toTimestampMillis(d.fecha_encontrado) ||
                toTimestampMillis(d.fecha_aparicion) ||
                toTimestampMillis(d.fecha_actualizacion) ||
                toTimestampMillis(d.fecha_desaparicion);
            if (foundMs >= yearStartMs) {
                bucket.ubicados_anio += 1;
                if (anioActual === 2026) {
                    bucket.ubicados_2026 += 1;
                }
            }
        } else {
            bucket.activos += 1;
            if (isAmber) {
                bucket.amber_activos += 1;
            }
            const regMs =
                toTimestampMillis(d.fecha_desaparicion) ||
                toTimestampMillis(d.fecha_creacion);
            if (regMs >= recent7dCutoff) {
                bucket.nuevos_7d += 1;
            }
        }
    });

    const nacional = {
        activos: 0,
        ubicados_2026: 0,
        ubicados_anio: 0,
        ubicados_total: 0,
        amber_activos: 0,
        nuevos_7d: 0,
        total_registros: 0,
    };
    for (const bucket of Object.values(departamentos)) {
        nacional.activos += bucket.activos;
        nacional.ubicados_2026 += bucket.ubicados_2026;
        nacional.ubicados_anio += bucket.ubicados_anio;
        nacional.ubicados_total += bucket.ubicados_total;
        nacional.amber_activos += bucket.amber_activos;
        nacional.nuevos_7d += bucket.nuevos_7d;
    }
    nacional.total_registros = nacional.activos + nacional.ubicados_total;

    const payload = {
        anio_actual: anioActual,
        actualizado: admin.firestore.FieldValue.serverTimestamp(),
        fecha_hora: new Date().toLocaleString("es-PE", {timeZone: "America/Lima"}),
        source: "firestore_consolidated",
        nacional,
        departamentos,
    };

    await admin.firestore()
        .collection("system_status")
        .doc("estadisticas_departamentos")
        .set(payload);

    console.log(
        `📊 [STATS DEPARTAMENTOS] Activos=${nacional.activos} | Ubicados ${anioActual}=${nacional.ubicados_anio} | AMBER=${nacional.amber_activos}`,
    );
    return payload;
}

/**
 * Parsea una fecha del portal PNP al formato ISO.
 */
function parsePnpDate(dateStr) {
    if (!dateStr) return null;
    const clean = dateStr.trim().toLowerCase();
    const isPM = clean.includes("p.m.") || clean.includes("pm");
    const isAM = clean.includes("a.m.") || clean.includes("am");
    const stripped = clean.replace(/[a-z.\s]/g, " ").trim();
    const parts = stripped.split(/[\s/:]+/);
    if (parts.length >= 3) {
        try {
            let [day, month, year] = [parseInt(parts[0]), parseInt(parts[1]), parseInt(parts[2])];
            let hour = parts.length > 3 ? parseInt(parts[3]) : 0;
            const minute = parts.length > 4 ? parseInt(parts[4]) : 0;
            const second = parts.length > 5 ? parseInt(parts[5]) : 0;
            if (isPM && hour < 12) hour += 12;
            if (isAM && hour === 12) hour = 0;
            const pad = (n) => String(n).padStart(2, "0");
            return `${year}-${pad(month)}-${pad(day)}T${pad(hour)}:${pad(minute)}:${pad(second)}Z`;
        } catch (e) {
            return null;
        }
    }
    return null;
}

/**
 * Genera keywords de búsqueda a partir de los campos del caso.
 */
function generateKeywords(name, lugar, dept) {
    const words = new Set();
    const raw = `${name} ${lugar || ""} ${dept || ""}`.toLowerCase();
    const clean = raw.normalize("NFD").replace(/[\u0300-\u036f]/g, "");
    const tokens = [...raw.split(/[\s\-,./;:]+/), ...clean.split(/[\s\-,./;:]+/)];
    for (const t of tokens) {
        const trimmed = t.trim();
        if (trimmed.length >= 2) {
            words.add(trimmed);
            for (let l = 2; l <= Math.min(trimmed.length, 7); l++) {
                words.add(trimmed.substring(0, l));
            }
        }
    }
    return [...words].sort().slice(0, 80);
}

/**
 * Consulta la API del portal PNP con barrido alfabético para superar el límite de 200 del servidor.
 */
async function fetchPnpCases(tipo) {
    const itemsByDni = new Map();
    const alphabet = "abcdefghijklmnopqrstuvwxyz";
    const sexos = tipo === "3" ? ["M"] : ["F", "M"];

    for (const s of sexos) {
        for (const char of alphabet) {
            try {
                const body = `Nombre=${char}&Sexo=${s}&Edad=&Nacionalidad=&Tipo=${tipo}`;
                const controller = new AbortController();
                const timeout = setTimeout(() => controller.abort(), 12000);

                const response = await fetch(PNP_API_URL, {
                    method: "POST",
                    headers: PNP_HEADERS,
                    body: body,
                    signal: controller.signal,
                });
                clearTimeout(timeout);

                if (response.ok) {
                    const data = await response.json();
                    for (const item of data) {
                        const dni = item.DNI;
                        if (dni && !itemsByDni.has(dni)) {
                            item.SEXO_OFICIAL = s === "F" ? "FEMENINO" : "MASCULINO";
                            itemsByDni.set(dni, item);
                        }
                    }
                }
            } catch (e) {
                continue;
            }
        }
    }

    return [...itemsByDni.values()];
}

/**
 * Descarga una imagen y la sube a Firebase Storage, retorna la URL pública.
 */
async function downloadAndUploadPhoto(imageUrl, storagePath) {
    if (!imageUrl) return null;

    try {
        const controller = new AbortController();
        const timeout = setTimeout(() => controller.abort(), 20000);

        const response = await fetch(imageUrl, {
            headers: {"User-Agent": PNP_HEADERS["User-Agent"]},
            signal: controller.signal,
        });
        clearTimeout(timeout);

        if (!response.ok) return null;

        const buffer = Buffer.from(await response.arrayBuffer());
        if (buffer.length < 1000) return null;

        const bucket = admin.storage().bucket(STORAGE_BUCKET_NAME);
        const file = bucket.file(storagePath);
        const downloadToken = require("crypto").randomUUID();

        await file.save(buffer, {
            metadata: {
                contentType: "image/jpeg",
                metadata: {firebaseStorageDownloadTokens: downloadToken},
            },
        });

        const publicUrl = `https://firebasestorage.googleapis.com/v0/b/${STORAGE_BUCKET_NAME}/o/${encodeURIComponent(storagePath)}?alt=media&token=${downloadToken}`;
        return publicUrl;
    } catch (e) {
        console.warn(`⚠️ Error subiendo foto ${storagePath}: ${e.message}`);
        return null;
    }
}

/**
 * Intenta descargar la imagen de la Nota de Alerta oficial del portal PNP.
 * El portal PNP muestra la nota en una página HTML, pero la imagen del afiche
 * se puede extraer directamente desde el HTML del detalle.
 * Descarga la imagen del afiche, la sube a Storage, retorna la URL pública.
 */
async function downloadNotaAlertaImage(dni, safeId) {
    try {
        // Intentar con endpoint de menores y adultos
        const endpoints = [
            `https://desaparecidosenperu.policia.gob.pe/Desaparecidos/nota_alerta_menor?id=${dni}`,
            `https://desaparecidosenperu.policia.gob.pe/Desaparecidos/nota_alerta_mujer?id=${dni}`,
        ];

        let detailHtml = null;
        let validUrl = null;

        for (const url of endpoints) {
            try {
                const controller = new AbortController();
                const timeout = setTimeout(() => controller.abort(), 12000);
                const response = await fetch(url, {
                    headers: PNP_HEADERS,
                    signal: controller.signal,
                });
                clearTimeout(timeout);

                if (response.ok) {
                    const html = await response.text();
                    if (html.includes("NOTA DE ALERTA") && html.includes("DATOS DE LA PERSONA DESAPARECIDA")) {
                        detailHtml = html;
                        validUrl = url;
                        break;
                    }
                }
            } catch (e) {
                continue;
            }
        }

        if (!detailHtml || !validUrl) {
            return {fichaUrl: null, detailUrl: null};
        }

        // No usar imágenes crudas de rostro (/archivos/fotos_desaparecidos/ ni
        // /archivos/sistema_denuncias/imagenes/) como si fueran la Nota de Alerta completa.
        // Las capturas completas HD de #idContenedor se generan vía headless browser/Pillow
        // en el runner de remediación (`scripts/sync_desaparecidos_pnp.py`).
        return {fichaUrl: null, detailUrl: validUrl};
    } catch (e) {
        console.warn(`⚠️ Error procesando Nota de Alerta para ${safeId}: ${e.message}`);
        return {fichaUrl: null, detailUrl: null};
    }
}

/**
 * Construye el safe_id a partir del DNI codificado del portal PNP.
 */
function buildSafeId(dni) {
    return `pnp_${dni.replace(/[?&=%]/g, "_")}`;
}

/**
 * =============================================================================
 * MOTOR CENTRAL DE SINCRONIZACIÓN Y AUDITORÍA PNP (TRIPLE CAPA)
 * =============================================================================
 * Ejecuta el barrido alfabético en la API de la PNP, concilia casos nuevos y
 * ubicados, descarga imágenes y registra cada ejecución en `pnp_sync_history`.
 * =============================================================================
 */
async function executePnpSync(origen = "Cloud Function (Programada 4h)") {
    console.log(`🔍 [SYNC MOTOR] Iniciando ciclo de sincronización [Origen: ${origen}]...`);
    const startTime = Date.now();
    const stats = {
        nuevos: 0,
        ubicados_transicionados: 0,
        errores: 0,
        total_portal: 0,
        total_ubicados_portal: 0,
    };
    const nuevosNombres = [];
    const transicionadosNombres = [];

    try {
        // ─── FASE 0: Obtener IDs existentes en Firestore ───
        console.log("📦 Obteniendo casos existentes en Firestore...");
        const existingIds = new Set();
        const existingSnap = await admin.firestore().collection("desaparecidos").select().get();
        existingSnap.forEach((doc) => existingIds.add(doc.id));
        console.log(`   📋 ${existingIds.size} casos ya registrados en Firestore.`);

        // ─── FASE 1: Obtener casos activos del portal PNP (Menores + Adultos) ───
        console.log("📡 Consultando portal PNP con barrido alfabético...");
        const [menores, adultos] = await Promise.all([
            fetchPnpCases(1),
            fetchPnpCases(2),
        ]);
        console.log(`   ⚡ Portal: ${menores.length} menores + ${adultos.length} adultos`);

        // Unificar por DNI (sin duplicados entre categorías)
        const allActiveByDni = new Map();
        for (const c of menores) {
            if (c.DNI) allActiveByDni.set(c.DNI, {...c, _tipo: 1, _cat: "MENORES"});
        }
        for (const c of adultos) {
            if (c.DNI && !allActiveByDni.has(c.DNI)) {
                allActiveByDni.set(c.DNI, {...c, _tipo: 2, _cat: "ADULTOS"});
            }
        }
        stats.total_portal = allActiveByDni.size;

        // ─── FASE 2: Identificar e ingestar casos nuevos ───
        const nuevos = [];
        for (const [dni, caso] of allActiveByDni) {
            const safeId = buildSafeId(dni);
            if (!existingIds.has(safeId)) {
                nuevos.push({safeId, dni, caso});
            }
        }
        console.log(`🆕 Se identificaron ${nuevos.length} casos NUEVOS para ingestar.`);

        // Procesar en lotes de 5 (reducido para dar tiempo a descarga de notas)
        const BATCH_SIZE = 5;
        const suppressIndividualSyncPush = nuevos.length > 1;
        const freshSyncedCases = [];
        for (let i = 0; i < nuevos.length; i += BATCH_SIZE) {
            const batch = nuevos.slice(i, i + BATCH_SIZE);
            const promises = batch.map(async ({safeId, dni, caso}) => {
                try {
                    const nombreCompleto = (caso.NOMBRE_COMPLETO || "").trim().toUpperCase();
                    const partsName = nombreCompleto.split(/\s+/);
                    const nombres = partsName.slice(0, Math.ceil(partsName.length / 2)).join(" ");
                    const apellidos = partsName.slice(Math.ceil(partsName.length / 2)).join(" ");

                    // Descargar y subir foto a Storage
                    const photoUrl = caso.IMAGEN || caso.RUTA_IMAGEN;
                    const storagePhotoUrl = await downloadAndUploadPhoto(
                        photoUrl,
                        `desaparecidos/fotos/${safeId}.jpg`,
                    );

                    if (!storagePhotoUrl) {
                        console.warn(`   ⚠️ Sin foto para ${safeId}, omitido.`);
                        stats.errores++;
                        return;
                    }

                    // 📄 Descargar Nota de Alerta
                    let fichaUrl = "";
                    let detailUrl = "";
                    try {
                        const notaResult = await downloadNotaAlertaImage(dni, safeId);
                        fichaUrl = notaResult.fichaUrl || "";
                        detailUrl = notaResult.detailUrl || "";
                        if (fichaUrl) {
                            console.log(`   📄 [NOTA] Nota de Alerta descargada para ${safeId}`);
                        } else if (detailUrl) {
                            console.log(`   ℹ️ [NOTA] Página de detalle hallada pero sin imagen HD para ${safeId} (se marcará para auto-heal)`);
                        }
                    } catch (notaErr) {
                        console.warn(`   ⚠️ Error descargando Nota de Alerta para ${safeId}: ${notaErr.message}`);
                    }

                    // Parsear lugar geográfico
                    const lugar = (caso.LUGAR_DESAPARICION || "").trim();
                    const lugarParts = lugar.split("-").map((p) => p.trim()).filter(Boolean);
                    const departamento = normalizeDepartment(lugarParts[0] || "");
                    const provincia = (lugarParts[1] || departamento).toUpperCase();
                    const distrito = (lugarParts[2] || provincia).toUpperCase();

                    const fechaDesaparicion = parsePnpDate(caso.FECHA_DESAPARICION) ||
                        new Date().toISOString();
                    const exp = new Date(new Date(fechaDesaparicion).getTime() + 240 * 86400000);

                    const sexo = determineSexo(nombreCompleto, "", caso.SEXO_OFICIAL || "");
                    const keywords = generateKeywords(nombreCompleto, lugar, departamento);

                    const vestimenta = (caso.VESTIMENTA || "").trim();
                    const detalles = [
                        caso.EDAD_PERSONA ? `Edad: ${caso.EDAD_PERSONA} años` : "",
                        vestimenta ? `Vestimenta: ${vestimenta}` : "",
                        `Lugar: ${lugar}`,
                    ].filter(Boolean).join(". ");

                    const caseData = {
                        nombres: nombres,
                        apellidos: apellidos,
                        nombre: nombreCompleto,
                        sexo: sexo,
                        foto_url: storagePhotoUrl,
                        imagen_ficha_url: fichaUrl,
                        detail_url_pnp: detailUrl,
                        unidad_a_cargo: "DIVINPD_PNP",
                        departamento: departamento,
                        provincia: provincia,
                        distrito: distrito,
                        telefono_contacto: "01 418-4030",
                        detalles_adicionales: detalles || "Caso registrado desde fuente pública informativa.",
                        fecha_desaparicion: admin.firestore.Timestamp.fromDate(new Date(fechaDesaparicion)),
                        fecha_creacion: admin.firestore.FieldValue.serverTimestamp(),
                        fecha_actualizacion: admin.firestore.FieldValue.serverTimestamp(),
                        fecha_expiracion: admin.firestore.Timestamp.fromDate(exp),
                        estado: "activo",
                        safe_id: safeId,
                        keywords: keywords,
                        origen_datos: "PNP_CLOUD_FUNCTION_SYNC",
                        necesita_nota_alerta: fichaUrl ? false : true,
                        suppress_individual_push: suppressIndividualSyncPush,
                    };

                    await admin.firestore().collection("desaparecidos").doc(safeId).set(caseData);
                    stats.nuevos++;
                    nuevosNombres.push(`${nombreCompleto} (${departamento})`);
                    if (isCaseFreshForPush(caseData, 21)) {
                        freshSyncedCases.push({id: safeId, data: caseData, isAmber: false});
                    }
                    console.log(`   ✅ [NUEVO] ${nombreCompleto} (${safeId}) | Nota: ${fichaUrl ? "SÍ" : "PENDIENTE"}`);
                } catch (e) {
                    console.error(`   ❌ Error procesando ${safeId}: ${e.message}`);
                    stats.errores++;
                }
            });
            await Promise.all(promises);
        }

        // Si ingresaron varios casos juntos, enviar resúmenes segmentados por departamento
        if (suppressIndividualSyncPush && freshSyncedCases.length > 0) {
            try {
                const batchResult = await dispatchDepartmentGroupedSyncAlerts(freshSyncedCases);
                console.log(
                    `📣 [BATCH_PUSH] Resúmenes por departamento enviados: ${batchResult.sent} entregas en ${batchResult.departments} departamentos.`,
                );
            } catch (summaryErr) {
                console.warn("⚠️ Aviso enviando resumen de lote:", summaryErr.message);
            }
        }

        // ─── FASE 2.5: AUTO-HEAL — Reparar casos existentes sin Nota de Alerta ───
        console.log("🩹 [AUTO-HEAL] Buscando casos existentes sin Nota de Alerta...");
        try {
            const sinNotaSnap = await admin.firestore()
                .collection("desaparecidos")
                .where("necesita_nota_alerta", "==", true)
                .where("estado", "==", "activo")
                .limit(20)
                .get();

            let healedCount = 0;
            for (const doc of sinNotaSnap.docs) {
                const data = doc.data();
                const docDni = (data.safe_id || doc.id).replace("pnp_", "");
                try {
                    const notaResult = await downloadNotaAlertaImage(docDni, doc.id);
                    if (notaResult.fichaUrl) {
                        await doc.ref.update({
                            imagen_ficha_url: notaResult.fichaUrl,
                            detail_url_pnp: notaResult.detailUrl || "",
                            necesita_nota_alerta: false,
                            fecha_actualizacion: admin.firestore.FieldValue.serverTimestamp(),
                        });
                        healedCount++;
                        console.log(`   🩹 [HEAL] Nota de Alerta vinculada a ${doc.id}`);
                    }
                } catch (e) {
                    // Continuar con el siguiente
                }
            }
            if (healedCount > 0) {
                console.log(`   ✅ ${healedCount} casos reparados con Nota de Alerta.`);
            } else if (sinNotaSnap.size === 0) {
                console.log("   ✅ Todos los casos tienen su Nota de Alerta.");
            } else {
                console.log(`   ⚠️ ${sinNotaSnap.size} casos pendientes, no se encontraron imágenes HD aún.`);
            }
        } catch (healErr) {
            console.warn(`   ⚠️ Error en auto-heal: ${healErr.message}`);
        }

        // ─── FASE 3: Conciliación de UBICADOS ───
        console.log("🔄 [FASE UBICADOS] Consultando sección oficial de personas ubicadas...");
        const ubicados = await fetchPnpCases(4);
        stats.total_ubicados_portal = ubicados.length;
        console.log(`   📡 Portal reporta ${ubicados.length} personas UBICADAS.`);

        const ubicadosMap = new Map();
        for (const u of ubicados) {
            if (u.DNI) {
                const sId = buildSafeId(u.DNI);
                ubicadosMap.set(sId, (u.NOMBRE_COMPLETO || sId).trim().toUpperCase());
            }
        }

        // Transicionar casos activos que ahora están en UBICADOS
        const activosSnap = await admin.firestore()
            .collection("desaparecidos")
            .where("estado", "==", "activo")
            .get();

        const transitionBatch = admin.firestore().batch();
        let batchCount = 0;

        const suppressBulkFoundPush = activosSnap.docs.filter((doc) => ubicadosMap.has(doc.id)).length > 1;
        activosSnap.forEach((doc) => {
            if (ubicadosMap.has(doc.id)) {
                const now = new Date();
                const exp = new Date(now.getTime() + 240 * 86400000);
                const nombrePersona = doc.data().nombre || ubicadosMap.get(doc.id) || doc.id;
                const updateFields = {
                    estado: "encontrado",
                    fecha_aparicion: admin.firestore.FieldValue.serverTimestamp(),
                    fecha_expiracion: admin.firestore.Timestamp.fromDate(exp),
                    origen_ubicacion: `Sincronización Automática (${origen})`,
                    fecha_actualizacion: admin.firestore.FieldValue.serverTimestamp(),
                    suppress_status_push: suppressBulkFoundPush,
                };
                if (doc.data().tipo_alerta === "AMBER") {
                    updateFields.tipo_alerta = "DESAPARECIDO";
                }

                transitionBatch.update(doc.ref, updateFields);
                batchCount++;
                stats.ubicados_transicionados++;
                transicionadosNombres.push(nombrePersona);
                console.log(`   🎉 [UBICADA] ${doc.id} -> ${nombrePersona} a encontrado`);
            }
        });

        if (batchCount > 0) {
            await transitionBatch.commit();
            console.log(`   ✅ ${batchCount} casos transicionados a ENCONTRADO.`);
        }

        // ─── FASE 3.5: Conciliación diaria y expiración 3 días de Alerta AMBER ───
        try {
            const portalAmberIds = new Map();
            const amberEndpoints = [
                "https://desaparecidosenperu.policia.gob.pe/Desaparecidos/alerta_todo_emergencia",
                "https://desaparecidosenperu.policia.gob.pe/Desaparecidos/alerta_menores_emergencia",
                "https://desaparecidosenperu.policia.gob.pe/Desaparecidos/alerta_mujeres_emergencia",
                "https://desaparecidosenperu.policia.gob.pe/Desaparecidos/Index",
            ];
            for (const ep of amberEndpoints) {
                try {
                    const controller = new AbortController();
                    const tOut = setTimeout(() => controller.abort(), 12000);
                    const resp = await fetch(ep, {
                        headers: {"User-Agent": PNP_HEADERS["User-Agent"]},
                        signal: controller.signal,
                    });
                    clearTimeout(tOut);
                    if (resp.ok) {
                        const html = await resp.text();
                        const regex = /\/Desaparecidos\/alerta\/([A-Za-z0-9%=+_]+)/g;
                        let m;
                        while ((m = regex.exec(html)) !== null) {
                            const rawId = m[1];
                            let unq = rawId;
                            try {
                                unq = decodeURIComponent(rawId);
                            } catch (_) {
                                unq = rawId;
                            }
                            const sId = buildSafeId(unq.replace(/%/g, ""));
                            if (!portalAmberIds.has(sId)) portalAmberIds.set(sId, rawId);
                        }
                    }
                } catch (_) {
                    // Continuar con el siguiente endpoint AMBER si uno falla
                }
            }

            const nowAmber = new Date();
            const amberTtlMs = 3 * 86400000;
            const currentAmberSnap = await admin.firestore()
                .collection("desaparecidos")
                .where("tipo_alerta", "==", "AMBER")
                .get();
            const amberBatch = admin.firestore().batch();
            let amberOps = 0;

            currentAmberSnap.forEach((doc) => {
                const d = doc.data() || {};
                const est = String(d.estado || "activo").trim().toLowerCase();
                const expDate = (d.amber_expira_en && typeof d.amber_expira_en.toDate === "function") ?
                    d.amber_expira_en.toDate() :
                    null;
                const actDate = (d.amber_activada_en && typeof d.amber_activada_en.toDate === "function") ?
                    d.amber_activada_en.toDate() :
                    null;
                const desapDate = (d.fecha_desaparicion && typeof d.fecha_desaparicion.toDate === "function") ?
                    d.fecha_desaparicion.toDate() :
                    null;

                let expiredTtl = false;
                if (expDate) {
                    expiredTtl = nowAmber.getTime() >= expDate.getTime();
                } else if (actDate) {
                    expiredTtl = (nowAmber.getTime() - actDate.getTime()) >= amberTtlMs;
                } else if (!portalAmberIds.has(doc.id) && desapDate) {
                    expiredTtl = (nowAmber.getTime() - desapDate.getTime()) >= amberTtlMs;
                }

                const shouldDemote = est !== "activo" ||
                    expiredTtl ||
                    (portalAmberIds.size > 0 && !portalAmberIds.has(doc.id));
                if (shouldDemote) {
                    amberBatch.update(doc.ref, {
                        tipo_alerta: "DESAPARECIDO",
                        fecha_actualizacion: admin.firestore.FieldValue.serverTimestamp(),
                    });
                    amberOps++;
                }
            });

            for (const [sId, rawId] of portalAmberIds) {
                const docRef = admin.firestore().collection("desaparecidos").doc(sId);
                const snap = await docRef.get();
                if (!snap.exists) continue;
                const d = snap.data() || {};
                if (String(d.estado || "activo").trim().toLowerCase() !== "activo") continue;

                const actDate = (d.amber_activada_en && typeof d.amber_activada_en.toDate === "function") ?
                    d.amber_activada_en.toDate() :
                    nowAmber;
                const expDate = (d.amber_expira_en && typeof d.amber_expira_en.toDate === "function") ?
                    d.amber_expira_en.toDate() :
                    new Date(actDate.getTime() + amberTtlMs);
                if (nowAmber.getTime() >= expDate.getTime()) continue;

                if (String(d.tipo_alerta || "").toUpperCase() !== "AMBER" || !d.amber_expira_en) {
                    amberBatch.set(docRef, {
                        tipo_alerta: "AMBER",
                        amber_activada_en: admin.firestore.Timestamp.fromDate(actDate),
                        amber_expira_en: admin.firestore.Timestamp.fromDate(expDate),
                        portal_url: `https://desaparecidosenperu.policia.gob.pe/Desaparecidos/alerta/${rawId}`,
                        fecha_actualizacion: admin.firestore.FieldValue.serverTimestamp(),
                    }, {merge: true});
                    amberOps++;
                }
            }

            if (amberOps > 0) {
                await amberBatch.commit();
                console.log(`   🚨 [AMBER SYNC] ${amberOps} cambios AMBER aplicados (portal: ${portalAmberIds.size}).`);
            }
        } catch (amberErr) {
            console.warn(`   ⚠️ Error en conciliación AMBER: ${amberErr.message}`);
        }

        // ─── FASE 4: Guardar Auditoría en pnp_sync_history ───
        const elapsed = parseFloat(((Date.now() - startTime) / 1000).toFixed(1));
        const totalFirestore = existingIds.size + stats.nuevos;
        const mensajeExito = `Sync completado: +${stats.nuevos} nuevos, ${stats.ubicados_transicionados} pasaron a ubicados, portal registra ${stats.total_ubicados_portal} ubicados en total (${elapsed}s).`;

        const historyDoc = {
            timestamp: admin.firestore.FieldValue.serverTimestamp(),
            fecha_hora: new Date().toLocaleString("es-PE", {timeZone: "America/Lima"}),
            origen: origen,
            estado: "exitoso",
            casos_nuevos: stats.nuevos,
            total_ubicados_portal: stats.total_ubicados_portal,
            desaparecidos_a_ubicados: stats.ubicados_transicionados,
            total_portal_escaneados: stats.total_portal,
            total_firestore_actual: totalFirestore,
            duracion_segundos: elapsed,
            errores: stats.errores,
            nombres_transicionados: transicionadosNombres.slice(0, 50),
            nombres_nuevos: nuevosNombres.slice(0, 50),
            mensaje: mensajeExito,
        };

        const logRef = await admin.firestore().collection("pnp_sync_history").add(historyDoc);

        // ─── FASE 5: Actualizar estadisticas departamentales y system_status/sync_pnp ───
        let depSummary = null;
        try {
            depSummary = await computeAndPublishDepartmentStats();
        } catch (statsErr) {
            console.warn("⚠️ Error consolidando estadísticas departamentales:", statsErr.message);
        }

        await admin.firestore().collection("system_status").doc("sync_pnp").set({
            ultima_sincronizacion: admin.firestore.FieldValue.serverTimestamp(),
            fecha_hora: new Date().toLocaleString("es-PE", {timeZone: "America/Lima"}),
            estado: "al_dia",
            origen: origen,
            casos_nuevos: stats.nuevos,
            total_ubicados_portal: stats.total_ubicados_portal,
            total_ubicados_anio: depSummary?.nacional?.ubicados_anio ?? stats.total_ubicados_portal,
            total_activos_real: depSummary?.nacional?.activos ?? totalFirestore,
            total_amber_activos: depSummary?.nacional?.amber_activos ?? 0,
            desaparecidos_a_ubicados: stats.ubicados_transicionados,
            total_portal_escaneados: stats.total_portal,
            total_firestore_actual: totalFirestore,
            duracion_segundos: elapsed,
            errores: stats.errores,
            ultimo_log_id: logRef.id,
            mensaje: mensajeExito,
        }, {merge: true});

        console.log(`\n🎉 [SYNC EXITOSO] +${stats.nuevos} nuevos | ${stats.ubicados_transicionados} a ubicados | ${stats.total_ubicados_portal} ubicados PNP | ${elapsed}s`);

        // Disparar runner de captura HD de Notas de Alerta con Chrome en GitHub Actions si hay casos nuevos
        if (stats.nuevos > 0) {
            await triggerGitHubFichaWorkflow(stats.nuevos);
        }

        return {success: true, stats, logId: logRef.id, elapsed};
    } catch (error) {
        console.error("❌ Error crítico en motor de sincronización PNP:", error.message);
        const elapsed = parseFloat(((Date.now() - startTime) / 1000).toFixed(1));

        // Registrar en historial como error
        await admin.firestore().collection("pnp_sync_history").add({
            timestamp: admin.firestore.FieldValue.serverTimestamp(),
            fecha_hora: new Date().toLocaleString("es-PE", {timeZone: "America/Lima"}),
            origen: origen,
            estado: "error",
            casos_nuevos: 0,
            total_ubicados_portal: 0,
            desaparecidos_a_ubicados: 0,
            total_portal_escaneados: 0,
            total_firestore_actual: 0,
            duracion_segundos: elapsed,
            errores: 1,
            nombres_transicionados: [],
            nombres_nuevos: [],
            mensaje: `Falla en sincronización: ${error.message}`,
        });

        // Registrar fallo en status
        await admin.firestore().collection("system_status").doc("sync_pnp").set({
            estado: "error",
            ultimo_error: String(error.message).substring(0, 500),
            ultima_falla: admin.firestore.FieldValue.serverTimestamp(),
            origen: origen,
        }, {merge: true});

        // Intentar activar failover de GitHub Actions si aplica
        await triggerGitHubFailover(error.message);

        return {success: false, error: error.message};
    }
}

/**
 * Dispara el webhook de contingencia en GitHub Actions ante un fallo de Cloud Functions.
 */
async function triggerGitHubFailover(errorMessage) {
    const githubToken = process.env.GITHUB_TOKEN || process.env.GH_TOKEN;
    const githubRepo = process.env.GITHUB_REPO || "shamirdhc/alerta_desaparecidos";

    console.log(`⚠️ Activando Failover: Notificando a GitHub Actions (${githubRepo})...`);

    if (!githubToken) {
        console.warn("⚠️ GITHUB_TOKEN no configurado. GitHub Actions se activará mediante su schedule pasivo (cada 6h).");
        return false;
    }

    try {
        const response = await fetch(`https://api.github.com/repos/${githubRepo}/dispatches`, {
            method: "POST",
            headers: {
                "Accept": "application/vnd.github.v3+json",
                "Authorization": `Bearer ${githubToken}`,
                "User-Agent": "Firebase-Cloud-Function-Failover",
                "Content-Type": "application/json",
            },
            body: JSON.stringify({
                event_type: "pnp_sync_failover",
                client_payload: {
                    error: String(errorMessage),
                    timestamp: new Date().toISOString(),
                },
            }),
        });

        if (response.ok) {
            console.log("✅ Webhook de GitHub Actions activado con éxito.");
            return true;
        } else {
            console.error(`❌ Error en respuesta de GitHub API: ${response.status} ${response.statusText}`);
            return false;
        }
    } catch (e) {
        console.error("❌ Excepción al invocar GitHub Dispatch API:", e);
        return false;
    }
}

/**
 * Dispara el runner de captura HD de Notas de Alerta en GitHub Actions con Chrome headless.
 */
async function triggerGitHubFichaWorkflow(nuevosCount) {
    const githubToken = process.env.GITHUB_TOKEN || process.env.GH_TOKEN;
    const githubRepo = process.env.GITHUB_REPO || "shamirdhc/alerta_desaparecidos";

    console.log(`📄 Disparando GitHub Actions para captura HD de Notas de Alerta (${nuevosCount} casos)...`);

    if (!githubToken) {
        console.warn("⚠️ GITHUB_TOKEN no configurado en entorno. GitHub Actions se ejecutará vía cron para generar las notas.");
        return false;
    }

    try {
        const response = await fetch(`https://api.github.com/repos/${githubRepo}/dispatches`, {
            method: "POST",
            headers: {
                "Accept": "application/vnd.github.v3+json",
                "Authorization": `Bearer ${githubToken}`,
                "User-Agent": "Firebase-Cloud-Function-Fichas",
                "Content-Type": "application/json",
            },
            body: JSON.stringify({
                event_type: "pnp_sync_fichas",
                client_payload: {
                    nuevos: nuevosCount,
                    timestamp: new Date().toISOString(),
                },
            }),
        });

        if (response.ok) {
            console.log("✅ Webhook de Notas de Alerta enviado a GitHub Actions.");
            return true;
        } else {
            console.warn(`⚠️ Error en respuesta de GitHub API: ${response.status}`);
            return false;
        }
    } catch (e) {
        console.warn("⚠️ Excepción al invocar GitHub Dispatch para fichas:", e.message);
        return false;
    }
}

/**
 * 1. SINCRONIZACIÓN AUTOMÁTICA PROGRAMADA (cada 4 horas)
 */
exports.syncPnpCasesScheduled = onSchedule(
    {
        schedule: "every 4 hours",
        timeZone: "America/Lima",
        retryCount: 1,
        memory: "1GiB",
        timeoutSeconds: 540,
    },
    async () => {
        try {
            const statusSnap = await admin.firestore().collection("system_status").doc("sync_pnp").get();
            if (statusSnap.exists) {
                const statusData = statusSnap.data() || {};
                const lastSync = statusData.ultima_sincronizacion;
                const origen = String(statusData.origen || "");
                const estado = String(statusData.estado || "");
                if (
                    lastSync &&
                    typeof lastSync.toDate === "function" &&
                    estado === "al_dia" &&
                    !origen.includes("Cloud Function")
                ) {
                    const ageMs = Date.now() - lastSync.toDate().getTime();
                    const maxFreshMs = 4.5 * 60 * 60 * 1000;
                    if (ageMs >= 0 && ageMs < maxFreshMs) {
                        const ageMins = Math.round(ageMs / 60000);
                        console.log(`⏭️ [SKIP] Sync PNP ya ejecutado desde runner oficial (${origen}) hace ${ageMins} min.`);
                        return {success: true, skipped: true, reason: `Fresh sync from ${origen}`};
                    }
                }
            }
        } catch (checkErr) {
            console.warn("⚠️ Error verificando frescura de sync_pnp:", checkErr.message);
        }
        return await executePnpSync("Cloud Function (Programada 4h)");
    },
);

/**
 * 2. ENDPOINT CALLABLE para App Policial y SuperAdmin
 */
exports.triggerManualPnpSync = onCall(
    {
        memory: "1GiB",
        timeoutSeconds: 540,
    },
    async (request) => {
        if (!request.auth) {
            throw new HttpsError("unauthenticated", "Usuario no autenticado");
        }
        const authorized = await isPoliceAdminUser(request.auth.uid, request.auth.token);
        if (!authorized) {
            throw new HttpsError("permission-denied", "Solo SuperAdmin PNP puede ejecutar esta sincronización.");
        }
        console.log("👮 Solicitud manual de sincronización autorizada para UID:", request.auth.uid);
        return await executePnpSync(`Manual App (${request.auth.uid})`);
    },
);

/**
 * 3. ENDPOINT HTTP REST protegido para disparar y monitorear desde SuperAdmin / CI
 */
exports.apiSyncPnp = onRequest(
    {
        memory: "1GiB",
        timeoutSeconds: 540,
        cors: true,
        secrets: [syncApiSecret],
    },
    async (req, res) => {
        try {
            const configuredSecret = (syncApiSecret.value() || process.env.SYNC_API_SECRET || "").trim();
            const headerSecret = String(req.headers["x-sync-secret"] || "");
            const validSecret = configuredSecret.length > 0 && safeTimingEqual(headerSecret, configuredSecret);

            if (!validSecret) {
                const decoded = await verifyBearerToken(req);
                if (!decoded) {
                    return res.status(401).json({success: false, error: "Token de autenticación requerido."});
                }
                const authorized = await isPoliceAdminUser(decoded.uid, decoded);
                if (!authorized) {
                    return res.status(403).json({success: false, error: "Permisos de SuperAdmin PNP requeridos."});
                }
            }

            console.log("🌐 Solicitud HTTP autenticada de sincronización recibida");
            if (req.query.onlyStats === "true" || req.body?.onlyStats === true) {
                const statsPayload = await computeAndPublishDepartmentStats();
                return res.status(200).json({success: true, onlyStats: true, nacional: statsPayload.nacional});
            }
            const origen = req.query.origen || req.body?.origen || "HTTP SuperAdmin Web";
            const result = await executePnpSync(origen);
            return res.status(200).json(result);
        } catch (e) {
            return res.status(500).json({success: false, error: e.message});
        }
    },
);

/**
 * Mantiene `system_status/estadisticas_departamentos` actualizado incluso si la
 * sincronización fue ejecutada por el runner externo de GitHub Actions.
 */
exports.syncDepartmentStatsOnStatusUpdate = onDocumentWritten(
    {
        document: "system_status/sync_pnp",
        memory: "512MiB",
        timeoutSeconds: 120,
    },
    async () => {
        try {
            await computeAndPublishDepartmentStats();
        } catch (err) {
            console.warn("⚠️ Error en trigger de estadísticas departamentales:", err.message);
        }
    },
);

/**
 * 4. SINCRONIZACIÓN AUTOMÁTICA DE CUSTOM CLAIMS POLICIALES
 */
exports.syncPoliceCustomClaims = onDocumentWritten(
    "policias/{policeId}",
    async (event) => {
        const policeId = event.params.policeId;
        const afterSnap = event.data?.after;

        if (!afterSnap || !afterSnap.exists) {
            try {
                await admin.auth().setCustomUserClaims(policeId, {
                    police: false,
                    admin: false,
                    rol: "ciudadano",
                });
            } catch {
                // El usuario Auth pudo haberse eliminado previamente
            }
            return null;
        }

        const data = afterSnap.data() || {};
        const isAdmin = data.admin === true || data.rol === "superadmin";
        const rol = data.rol || (isAdmin ? "superadmin" : "policia");

        let targetUid = null;
        try {
            const byUid = await admin.auth().getUser(policeId);
            targetUid = byUid.uid;
        } catch {
            if (data.email) {
                try {
                    const byEmail = await admin.auth().getUserByEmail(String(data.email).trim().toLowerCase());
                    targetUid = byEmail.uid;
                } catch {
                    // Sin cuenta Auth vinculada aún
                }
            }
            if (!targetUid && data.telefono) {
                try {
                    const byPhone = await admin.auth().getUserByPhoneNumber(String(data.telefono).trim());
                    targetUid = byPhone.uid;
                } catch {
                    // Sin cuenta Auth vinculada aún
                }
            }
        }

        if (targetUid) {
            await admin.auth().setCustomUserClaims(targetUid, {
                police: true,
                admin: isAdmin,
                rol,
            });
            console.log("🛡️ Custom Claims sincronizados para efectivo UID:", targetUid);
        }
        return null;
    },
);

/**
 * 5. VINCULACIÓN SEGURA DE CUENTA POLICIAL AL AUTENTICARSE
 */
exports.linkMyPoliceAccount = onRequest(
    {cors: true, memory: "256MiB", timeoutSeconds: 30},
    async (req, res) => {
        if (req.method !== "POST") {
            return res.status(405).json({success: false, error: "Method not allowed"});
        }
        try {
            const decoded = await verifyBearerToken(req);
            if (!decoded) {
                return res.status(401).json({success: false, error: "No autenticado"});
            }

            const uid = decoded.uid;
            const email = String(decoded.email || "").trim().toLowerCase();
            const phone = String(decoded.phone_number || "").trim();
            const isVerifiedSuperAdmin = email === SUPERADMIN_EMAIL && decoded.email_verified === true;

            const policiasRef = admin.firestore().collection("policias");
            let matchedData = null;

            const uidDoc = await policiasRef.doc(uid).get();
            if (uidDoc.exists) {
                matchedData = uidDoc.data();
            } else if (email && decoded.email_verified === true) {
                const emailSnap = await policiasRef.where("email", "==", email).limit(1).get();
                if (!emailSnap.empty) {
                    matchedData = emailSnap.docs[0].data();
                }
            } else if (phone) {
                const phoneSnap = await policiasRef.where("telefono", "==", phone).limit(1).get();
                if (!phoneSnap.empty) {
                    matchedData = phoneSnap.docs[0].data();
                }
            }

            if (!matchedData && !isVerifiedSuperAdmin) {
                return res.status(403).json({success: false, error: "Registro policial no autorizado."});
            }

            const isAdmin = isVerifiedSuperAdmin || matchedData?.admin === true || matchedData?.rol === "superadmin";
            const rol = isVerifiedSuperAdmin ? "superadmin" : (matchedData?.rol || (isAdmin ? "superadmin" : "policia"));

            if (!uidDoc.exists && matchedData) {
                await policiasRef.doc(uid).set({
                    ...matchedData,
                    uid,
                    admin: isAdmin,
                    rol,
                }, {merge: true});
            }

            await admin.auth().setCustomUserClaims(uid, {
                police: true,
                admin: isAdmin,
                rol,
            });

            return res.status(200).json({success: true, police: true, admin: isAdmin, rol});
        } catch (e) {
            console.error("❌ Error en linkMyPoliceAccount:", e.message);
            return res.status(500).json({success: false, error: "Error vinculando cuenta"});
        }
    },
);

const GEMINI_RATE_BUCKETS = new Map();
const GEMINI_RATE_WINDOW_MS = 60 * 1000;

function checkGeminiRateLimit(uid, maxPerMin) {
    const now = Date.now();
    if (GEMINI_RATE_BUCKETS.size > 2000) {
        for (const [k, entry] of GEMINI_RATE_BUCKETS.entries()) {
            if (now - entry.windowStart >= GEMINI_RATE_WINDOW_MS) {
                GEMINI_RATE_BUCKETS.delete(k);
            }
        }
    }
    const existing = GEMINI_RATE_BUCKETS.get(uid);
    if (!existing || (now - existing.windowStart) >= GEMINI_RATE_WINDOW_MS) {
        GEMINI_RATE_BUCKETS.set(uid, {windowStart: now, count: 1});
        return true;
    }
    if (existing.count >= maxPerMin) {
        return false;
    }
    existing.count += 1;
    return true;
}

function extractJsonObjectFromText(rawText) {
    const clean = String(rawText || "").replace(/```(?:json)?/gi, "").replace(/```/g, "").trim();
    const startIdx = clean.indexOf("{");
    const endIdx = clean.lastIndexOf("}");
    const slice = (startIdx !== -1 && endIdx > startIdx) ?
        clean.substring(startIdx, endIdx + 1) :
        clean;
    return JSON.parse(slice);
}

/**
 * 6. PROXY SEGURO GEMINI IA (OCULTA LA API KEY DEL CLIENTE Y CONTROLA CUOTA)
 */
exports.geminiSecureProxy = onRequest(
    {cors: true, memory: "512MiB", timeoutSeconds: 60, secrets: [geminiApiKeySecret]},
    async (req, res) => {
        if (req.method !== "POST") {
            return res.status(405).json({success: false, error: "Method not allowed"});
        }

        const decoded = await verifyBearerToken(req);
        if (!decoded) {
            return res.status(401).json({success: false, error: "Autenticación requerida"});
        }

        const apiKey = (geminiApiKeySecret.value() || process.env.GEMINI_API_KEY || "").trim();
        if (!apiKey) {
            return res.status(501).json({success: false, code: "proxy_not_configured"});
        }

        const isPolice = await isPoliceUser(decoded.uid, decoded);
        const maxPerMin = isPolice ? 120 : 20;
        if (!checkGeminiRateLimit(decoded.uid, maxPerMin)) {
            return res.status(429).json({
                success: false,
                error: "Límite temporal de consultas IA alcanzado. Intenta nuevamente en un minuto.",
            });
        }

        const body = req.body || {};
        const action = String(body.action || "");

        try {
            if (action === "moderate_comment") {
                const text = String(body.text || "").trim();
                if (!text || text.length > 2500) {
                    return res.status(400).json({success: false, error: "Texto inválido"});
                }
                const prompt =
                    "Eres el Oficial Supervisor de Contenido de la PNP. Rechaza revictimización, culpabilización, " +
                    "especulación sexual, insultos o burlas. Acepta pistas útiles y mensajes respetuosos de apoyo. " +
                    "Responde SOLO JSON {\"aprobado\": true|false, \"motivo\": \"...\"}.\n\nMensaje:\n" + text;

                const rawText = await callGeminiRest(apiKey, [{text: prompt}], true, 0.0);
                const parsed = extractJsonObjectFromText(rawText);
                return res.status(200).json({
                    success: true,
                    aprobado: parsed.aprobado === true,
                    motivo: String(parsed.motivo || ""),
                });
            }

            if (action === "extract_nota") {
                if (!isPolice) {
                    return res.status(403).json({success: false, error: "Solo personal policial autorizado"});
                }
                const imageBase64 = String(body.imageBase64 || "");
                const mimeType = String(body.mimeType || "image/jpeg");
                if (!imageBase64 || imageBase64.length > 8000000) {
                    return res.status(400).json({success: false, error: "Imagen inválida o demasiado grande"});
                }
                const prompt =
                    "Extrae en un único JSON las claves: nombres, apellidos, dni, sexo, fechaNacimiento, edad, " +
                    "fechaDesaparicion, horaDesaparicion, departamento, provincia, distrito, direccionDetalle, " +
                    "caracteristicas, vestimenta, circunstancias, dependenciaPolicial, numeroDenuncia.";
                const rawText = await callGeminiRest(
                    apiKey,
                    [{text: prompt}, {inline_data: {mime_type: mimeType, data: imageBase64}}],
                    true,
                    0.1,
                );
                return res.status(200).json({success: true, data: extractJsonObjectFromText(rawText)});
            }

            if (action === "chat_guidance") {
                const prompt = String(body.prompt || "").trim();
                if (!prompt || prompt.length > 4000) {
                    return res.status(400).json({success: false, error: "Prompt inválido"});
                }
                const text = await callGeminiRest(apiKey, [{text: prompt}], false, 0.35);
                return res.status(200).json({success: true, text});
            }

            return res.status(400).json({success: false, error: "Acción no soportada"});
        } catch (e) {
            console.error("⚠️ [geminiSecureProxy] Error:", e.message);
            return res.status(502).json({success: false, error: "Servicio IA temporalmente no disponible"});
        }
    },
);

async function callGeminiRest(apiKey, parts, jsonMode, temperature) {
    let lastError = null;
    for (const model of GEMINI_PROXY_MODELS) {
        const controller = new AbortController();
        const timer = setTimeout(() => controller.abort(), 14000);
        try {
            const url = `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${apiKey}`;
            const payload = {
                contents: [{parts}],
                generationConfig: {
                    temperature,
                    ...(jsonMode ? {responseMimeType: "application/json"} : {}),
                },
            };
            const response = await fetch(url, {
                method: "POST",
                headers: {"Content-Type": "application/json"},
                body: JSON.stringify(payload),
                signal: controller.signal,
            });
            clearTimeout(timer);
            if (!response.ok) {
                throw new Error(`HTTP ${response.status}`);
            }
            const json = await response.json();
            const candidate = json?.candidates?.[0];
            if (json?.promptFeedback?.blockReason || candidate?.finishReason === "SAFETY") {
                return jsonMode ?
                    JSON.stringify({aprobado: false, motivo: "Bloqueado por filtros de seguridad y respeto."}) :
                    "";
            }
            const text = candidate?.content?.parts?.[0]?.text;
            if (text && String(text).trim().length > 0) {
                return String(text).trim();
            }
        } catch (err) {
            clearTimeout(timer);
            lastError = err;
        }
    }
    throw lastError || new Error("No Gemini model succeeded");
}

/**
 * 7. CONTADOR DENORMALIZADO DE COMENTARIOS (ELIMINA N+1 EN PANEL POLICIAL)
 */
exports.updateMissingPersonCommentsCount = onDocumentWritten(
    "desaparecidos/{missingPersonId}/comments/{commentId}",
    async (event) => {
        const missingPersonId = event.params.missingPersonId;
        const caseRef = admin.firestore().collection("desaparecidos").doc(missingPersonId);
        try {
            const countSnap = await caseRef.collection("comments").count().get();
            await caseRef.set({
                commentsCount: countSnap.data().count || 0,
            }, {merge: true});
        } catch (e) {
            console.warn("⚠️ Error actualizando commentsCount:", e.message);
        }
        return null;
    },
);

function escapeHtml(value) {
    return String(value ?? "")
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;")
        .replace(/"/g, "&quot;")
        .replace(/'/g, "&#39;");
}

/**
 * 8. DYNAMIC OPEN GRAPH + DEEP LINK LANDING PAGE (/caso/:id)
 * Entrega metadatos Open Graph para vistas previas en WhatsApp/Facebook/Telegram
 * y redirige a los navegadores hacia /?caso=:id dentro de la PWA Flutter.
 */
exports.shareCasePage = onRequest(
    {cors: true, invoker: "public"},
    async (req, res) => {
    try {
        const pathParts = (req.path || "").split("/").filter(Boolean);
        let rawId = "";
        const casoIdx = pathParts.indexOf("caso");
        if (casoIdx !== -1 && casoIdx + 1 < pathParts.length) {
            rawId = pathParts[casoIdx + 1];
        } else if (req.query.id) {
            rawId = String(req.query.id);
        } else if (req.query.caso) {
            rawId = String(req.query.caso);
        }

        const caseId = rawId.trim();
        if (!/^[a-zA-Z0-9_-]{3,128}$/.test(caseId)) {
            return res.redirect(302, "/");
        }

        const doc = await admin.firestore().collection("desaparecidos").doc(caseId).get();
        const data = doc.exists ? (doc.data() || {}) : {};
        const fullName = `${data.nombres || ""} ${data.apellidos || ""}`.trim() || "Persona Desaparecida";
        const depto = String(data.departamento || "Perú").trim();
        const estado = String(data.estado || "activo").toUpperCase();
        const rawImage = String(data.foto_url || data.imagen_ficha_url || "").trim();
        const ogImage = rawImage.startsWith("http") ?
            rawImage :
            "https://pnpalerta.web.app/icons/Icon-512.png";
        const isFound = estado === "ENCONTRADO" || estado === "LOCALIZADO";
        const title = isFound ?
            `✅ LOCALIZADO: ${fullName}` :
            `🚨 ALERTA DE BÚSQUEDA: ${fullName}`;
        const desc = isFound ?
            `Caso resuelto en ${depto}. Gracias a la solidaridad ciudadana.` :
            `Se busca en ${depto}. Ayúdanos a difundir y reportar cualquier pista al 114 / 105.`;
        const canonical = `https://pnpalerta.web.app/caso/${encodeURIComponent(caseId)}`;
        const appRedirect = `/?caso=${encodeURIComponent(caseId)}`;

        const safeTitle = escapeHtml(title);
        const safeDesc = escapeHtml(desc);
        const safeImage = escapeHtml(ogImage);
        const safeCanonical = escapeHtml(canonical);
        const safeIdJs = JSON.stringify(caseId);

        res.set("Cache-Control", "public, max-age=300, s-maxage=600");
        res.status(200).send(`<!DOCTYPE html>
<html lang="es">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>${safeTitle} | Alerta Desaparecidos Perú</title>
  <meta name="description" content="${safeDesc}" />
  <meta property="og:type" content="article" />
  <meta property="og:site_name" content="Alerta Desaparecidos Perú" />
  <meta property="og:title" content="${safeTitle}" />
  <meta property="og:description" content="${safeDesc}" />
  <meta property="og:image" content="${safeImage}" />
  <meta property="og:url" content="${safeCanonical}" />
  <meta name="twitter:card" content="summary_large_image" />
  <meta name="twitter:title" content="${safeTitle}" />
  <meta name="twitter:description" content="${safeDesc}" />
  <meta name="twitter:image" content="${safeImage}" />
  <link rel="canonical" href="${safeCanonical}" />
</head>
<body style="font-family:system-ui,-apple-system,sans-serif;background:#0E2336;color:#FFFFFF;display:flex;align-items:center;justify-content:center;min-height:100vh;margin:0;padding:24px;text-align:center;">
  <main style="max-width:420px;background:#14253B;padding:28px;border-radius:16px;border:1px solid #233852;">
    <p style="color:#D3AE68;font-size:11px;font-weight:800;letter-spacing:1.4px;margin:0 0 8px;">PLATAFORMA CIUDADANA DE BÚSQUEDA</p>
    <h1 style="font-size:20px;margin:0 0 10px;">${safeTitle}</h1>
    <p style="font-size:14px;color:#CBD5E1;line-height:1.5;margin:0 0 20px;">${safeDesc}</p>
    <a href="${escapeHtml(appRedirect)}" style="display:inline-block;background:#D3AE68;color:#0E2336;font-weight:800;padding:12px 22px;border-radius:10px;text-decoration:none;">Ver Ficha del Caso</a>
  </main>
  <script>
    (function(){
      var id = ${safeIdJs};
      window.location.replace('/?caso=' + encodeURIComponent(id));
    })();
  </script>
</body>
</html>`);
    } catch (err) {
        console.error("❌ [shareCasePage] Error:", err);
        res.redirect(302, "/");
    }
});

/**
 * 9. AVISO INFORMATIVO SILENCIOSO DE NUEVA ACTUALIZACIÓN DISPONIBLE (directOta)
 */
exports.notifyAppUpdateAvailable = onDocumentWritten(
    "app_config/version",
    async (event) => {
        try {
            const afterSnap = event.data?.after;
            if (!afterSnap || !afterSnap.exists) return null;

            const afterData = afterSnap.data() || {};
            const beforeData = event.data?.before?.data() || {};
            const newBuild = Number.parseInt(String(afterData.build_number || "0"), 10);
            const prevBuild = Number.parseInt(String(beforeData.build_number || "0"), 10);
            if (Number.isNaN(newBuild) || newBuild <= 0 || newBuild <= prevBuild) {
                return null;
            }

            const statusRef = admin.firestore().collection("system_status").doc("app_update_notify");
            const shouldNotify = await admin.firestore().runTransaction(async (tx) => {
                const statusDoc = await tx.get(statusRef);
                const lastNotified = Number.parseInt(
                    String(statusDoc.exists ? (statusDoc.data()?.lastNotifiedBuild || "0") : "0"),
                    10,
                );
                if (!Number.isNaN(lastNotified) && lastNotified >= newBuild) {
                    return false;
                }
                tx.set(statusRef, {
                    lastNotifiedBuild: newBuild,
                    lastNotifiedVersion: String(afterData.version || ""),
                    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
                }, {merge: true});
                return true;
            });
            if (!shouldNotify) return null;

            const version = String(afterData.version || "").trim() || `b${newBuild}`;
            const releaseNotes = String(afterData.release_notes || "").trim();
            const firstBullet = releaseNotes
                .split(/\r?\n/)
                .map((line) => line.replace(/^[•\-*\s]+/, "").trim())
                .find((line) => line.length > 0) ||
                "Mejoras de rendimiento, notificaciones y estabilidad.";
            const summaryLine = firstBullet.length > 110 ?
                `${firstBullet.substring(0, 107)}...` :
                firstBullet;

            const title = `🔄 Actualización disponible (v${version})`;
            const body = `${summaryLine}\nToca para ver novedades e instalar sin perder tus datos.`;

            const messageId = await admin.messaging().send({
                topic: "updates_direct_ota",
                notification: {title, body},
                data: toStringDataMap({
                    type: "app_update",
                    version,
                    buildNumber: String(newBuild),
                    title: String(afterData.title || title),
                    releaseNotes,
                    forceUpdate: String(afterData.force_update === true),
                }),
                android: {
                    priority: "normal",
                    ttl: 259200000,
                    collapseKey: "app_update",
                    notification: {
                        icon: "ic_stat_alerta",
                        color: "#D3AE68",
                        channelId: "app_updates_channel",
                        priority: "default",
                        defaultSound: false,
                        defaultVibrateTimings: false,
                        tag: "app_update",
                        clickAction: "FLUTTER_NOTIFICATION_CLICK",
                    },
                },
            });

            console.log(`🔄 [APP_UPDATE_PUSH] v${version}+${newBuild} enviado (${messageId})`);
            return {success: true, version, buildNumber: newBuild, messageId};
        } catch (error) {
            console.error("❌ Error notificando actualización de app:", error);
            return null;
        }
    },
);

/**
 * 10. DESPACHO AGRUPADO POR DEPARTAMENTO PARA SYNC DESDE SCRIPTS / ACTIONS
 */
exports.processSyncPushBatch = onDocumentCreated(
    "sync_push_batches/{batchId}",
    async (event) => {
        const snap = event.data;
        if (!snap || !snap.exists) return null;
        const payload = snap.data() || {};
        if (payload.processed === true) return null;

        try {
            const rawCases = Array.isArray(payload.cases) ? payload.cases : [];
            const summary = await dispatchDepartmentGroupedSyncAlerts(rawCases);
            await snap.ref.set({
                processed: true,
                processedAt: admin.firestore.FieldValue.serverTimestamp(),
                summary,
            }, {merge: true});
            return summary;
        } catch (error) {
            console.error("❌ Error procesando sync_push_batches:", error);
            await snap.ref.set({
                processed: false,
                error: String(error.message || error),
            }, {merge: true});
            return null;
        }
    },
);


