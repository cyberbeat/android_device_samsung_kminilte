/*
 * wlq - minimal Broadcom wl/dhd query tool for bcmdhd (kminilte, BCM4334).
 *
 * Talks to the dongle through the driver's SIOCDEVPRIVATE ioctl path
 * (dhd_ioctl_entry), the same interface Broadcom's proprietary "wl" and
 * "dhd" utilities use.
 *
 *   wlq counters [interval]   tx/rx counters (with interval: deltas, loop)
 *   wlq getint <iovar>        firmware int iovar (e.g. qtxpower, btc_mode)
 *   wlq setint <iovar> <val>  set firmware int iovar
 *   wlq ioctl <cmd>           firmware int ioctl get (e.g. 85=PM, 127=RSSI)
 *   wlq chanim                channel interference stats
 *   wlq dhdget <iovar>        driver (dhd) int iovar, e.g. msglevel
 *   wlq dhdset <iovar> <val>  set driver int iovar
 *   wlq dhddump               driver/bus dump (dhd "dump")
 */
#include <errno.h>
#include <net/if.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>
#include <linux/sockios.h>

#define WLC_GET_VAR 262
#define WLC_SET_VAR 263
#define DHD_GET_VAR 2
#define DHD_SET_VAR 3
#define DHD_IOCTL_MAGIC 0x00444944
#define BUFLEN 8192

/* wl_ioctl_t + trailing "driver" word read by dhd_ioctl_entry */
struct wl_ioc {
    uint32_t cmd;
    void *buf;
    uint32_t len;
    uint8_t set;
    uint32_t used;
    uint32_t needed;
    uint32_t driver;
};

/* wl_cnt_t, version 10 (include/wlioctl.h); only the prefix we read */
typedef struct {
    uint16_t version, length;
    uint32_t txframe, txbyte, txretrans, txerror, txctl, txprshort, txserr,
            txnobuf, txnoassoc, txrunt, txchit, txcmiss;
    uint32_t txuflo, txphyerr, txphycrs;
    uint32_t rxframe, rxbyte, rxerror, rxctl, rxnobuf, rxnondata, rxbadds,
            rxbadcm, rxfragerr, rxrunt, rxgiant, rxnoscb, rxbadproto,
            rxbadsrcmac, rxbadda, rxfilter;
    uint32_t rxoflo, rxuflo[6];
    uint32_t d11cnt_txrts_off, d11cnt_rxcrc_off, d11cnt_txnocts_off;
    uint32_t dmade, dmada, dmape, reset, tbtt, txdmawar, pkt_callback_reg_fail;
    uint32_t txallfrm, txrtsfrm, txctsfrm, txackfrm, txdnlfrm, txbcnfrm,
            txfunfl[6], rxtoolate, txfbw, txtplunfl, txphyerror, rxfrmtoolong,
            rxfrmtooshrt, rxinvmachdr, rxbadfcs, rxbadplcp, rxcrsglitch, rxstrt,
            rxdfrmucastmbss, rxmfrmucastmbss, rxcfrmucast, rxrtsucast,
            rxctsucast, rxackucast, rxdfrmocast, rxmfrmocast, rxcfrmocast,
            rxrtsocast, rxctsocast, rxdfrmmcast, rxmfrmmcast, rxcfrmmcast,
            rxbeaconmbss, rxdfrmucastobss, rxbeaconobss, rxrsptmout, bcntxcancl,
            rxf0ovfl, rxf1ovfl, rxf2ovfl, txsfovfl, pmqovfl, rxcgprqfrm,
            rxcgprsqovfl, txcgprsfail, txcgprssuc, prs_timeout, rxnack,
            frmscons, txnack, rxback, txback;
    uint32_t txfrag, txmulti, txfail, txretry, txretrie, rxdup, txrts,
            txnocts, txnoack, rxfrag, rxmulti, rxcrc, txfrmsnt, rxundec;
} wl_cnt_t;

static const char *ifname = "wlan0";
static int sock = -1;

static int do_ioctl(uint32_t cmd, void *buf, uint32_t len, int set, uint32_t driver) {
    struct wl_ioc ioc = { .cmd = cmd, .buf = buf, .len = len, .set = set, .driver = driver };
    struct ifreq ifr;
    memset(&ifr, 0, sizeof(ifr));
    strncpy(ifr.ifr_name, ifname, IFNAMSIZ - 1);
    ifr.ifr_data = (void *)&ioc;
    if (ioctl(sock, SIOCDEVPRIVATE, &ifr) < 0) {
        fprintf(stderr, "ioctl cmd %u failed: %s\n", cmd, strerror(errno));
        return -1;
    }
    return 0;
}

/* buf holds "name\0" [+ params]; result overwrites buf */
static int iovar_get(const char *name, void *buf, uint32_t len, uint32_t driver) {
    memset(buf, 0, len);
    strcpy(buf, name);
    return do_ioctl(driver ? DHD_GET_VAR : WLC_GET_VAR, buf, len, 0, driver);
}

static int iovar_setint(const char *name, int32_t val, uint32_t driver) {
    char buf[128];
    size_t n = strlen(name) + 1;
    memset(buf, 0, sizeof(buf));
    memcpy(buf, name, n);
    memcpy(buf + n, &val, sizeof(val));
    return do_ioctl(driver ? DHD_SET_VAR : WLC_SET_VAR, buf, n + sizeof(val), 1, driver);
}

#define F(x) { #x, offsetof(wl_cnt_t, x) }
static const struct { const char *n; size_t off; } fields[] = {
    F(txframe), F(txretrans), F(txerror), F(txctl), F(txnobuf), F(txserr),
    F(txphyerr), F(txallfrm), F(txfail), F(txretry), F(txretrie), F(txnoack),
    F(txrts), F(txnocts), F(rxackucast), F(rxrsptmout), F(rxframe), F(rxctl),
    F(rxbeaconmbss), F(rxbeaconobss), F(rxdfrmucastmbss), F(rxmfrmucastmbss),
    F(rxbadfcs), F(rxbadplcp), F(rxcrsglitch), F(rxcrc), F(rxstrt), F(rxdup),
    F(reset), F(txphyerror), F(rxtoolate),
};

static int counters(int interval) {
    static char buf[BUFLEN], prev[BUFLEN];
    int first = 1;
    for (;;) {
        if (iovar_get("counters", buf, sizeof(buf), 0)) return 1;
        wl_cnt_t *c = (wl_cnt_t *)buf;
        if (first)
            printf("wl_cnt_t version %u length %u (tool expects v10)\n", c->version, c->length);
        if (!interval) {
            for (size_t i = 0; i < sizeof(fields) / sizeof(fields[0]); i++)
                printf("%-16s %u\n", fields[i].n, *(uint32_t *)(buf + fields[i].off));
            return 0;
        }
        if (!first) {
            char tbuf[16];
            time_t t = time(NULL);
            strftime(tbuf, sizeof(tbuf), "%H:%M:%S", localtime(&t));
            printf("%s", tbuf);
            for (size_t i = 0; i < sizeof(fields) / sizeof(fields[0]); i++) {
                uint32_t d = *(uint32_t *)(buf + fields[i].off) - *(uint32_t *)(prev + fields[i].off);
                if (d) printf(" %s=%u", fields[i].n, d);
            }
            printf("\n");
            fflush(stdout);
        }
        memcpy(prev, buf, sizeof(buf));
        first = 0;
        sleep(interval);
    }
}

static int chanim(void) {
    static unsigned char buf[BUFLEN];
    /* name\0 + wl_chanim_stats_t param {buflen, version, count} */
    memset(buf, 0, sizeof(buf));
    strcpy((char *)buf, "chanim_stats");
    uint32_t param[3] = { 64, 0, 1 };
    memcpy(buf + strlen("chanim_stats") + 1, param, sizeof(param));
    if (do_ioctl(WLC_GET_VAR, buf, sizeof(buf), 0, 0)) return 1;
    uint32_t *h = (uint32_t *)buf;
    printf("buflen %u version %u count %u\n", h[0], h[1], h[2]);
    unsigned char *s = buf + 12;
    uint32_t glitch, badplcp;
    memcpy(&glitch, s, 4);
    memcpy(&badplcp, s + 4, 4);
    printf("glitchcnt/s %u badplcp/s %u\nccastats(0-255):", glitch, badplcp);
    static const char *cca[] = { "txdur", "ibss", "obss", "noctg", "nopkt", "doze", "txop", "gdtxdur", "bdtxdur" };
    for (int i = 0; i < 9; i++) printf(" %s=%u", cca[i], s[8 + i]);
    printf("\nbgnoise %d dBm\nraw:", (int8_t)s[17]);
    for (int i = 0; i < 40; i++) printf(" %02x", s[i]);
    printf("\n");
    return 0;
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "usage: wlq counters [interval] | getint <iovar> | setint <iovar> <v> |\n"
                        "       ioctl <cmd> | chanim | dhdget <iovar> | dhdset <iovar> <v> | dhddump\n");
        return 2;
    }
    if (getenv("WLQ_IF")) ifname = getenv("WLQ_IF");
    sock = socket(AF_INET, SOCK_DGRAM, 0);
    if (sock < 0) { perror("socket"); return 1; }

    const char *cmd = argv[1];
    static char buf[BUFLEN];
    if (!strcmp(cmd, "counters"))
        return counters(argc > 2 ? atoi(argv[2]) : 0);
    if (!strcmp(cmd, "chanim"))
        return chanim();
    if ((!strcmp(cmd, "getint") || !strcmp(cmd, "dhdget")) && argc > 2) {
        uint32_t drv = cmd[0] == 'd' ? DHD_IOCTL_MAGIC : 0;
        if (iovar_get(argv[2], buf, sizeof(buf), drv)) return 1;
        int32_t v;
        memcpy(&v, buf, 4);
        printf("%s = %d (0x%x)\n", argv[2], v, (uint32_t)v);
        return 0;
    }
    if ((!strcmp(cmd, "setint") || !strcmp(cmd, "dhdset")) && argc > 3) {
        uint32_t drv = cmd[0] == 'd' ? DHD_IOCTL_MAGIC : 0;
        return iovar_setint(argv[2], (int32_t)strtol(argv[3], NULL, 0), drv) ? 1 : 0;
    }
    if (!strcmp(cmd, "ioctl") && argc > 2) {
        int32_t v = 0;
        if (do_ioctl((uint32_t)strtoul(argv[2], NULL, 0), &v, sizeof(v), 0, 0)) return 1;
        printf("ioctl %s = %d (0x%x)\n", argv[2], v, (uint32_t)v);
        return 0;
    }
    if (!strcmp(cmd, "dhddump")) {
        if (iovar_get("dump", buf, sizeof(buf), DHD_IOCTL_MAGIC)) return 1;
        buf[sizeof(buf) - 1] = 0;
        fputs(buf, stdout);
        return 0;
    }
    fprintf(stderr, "unknown command\n");
    return 2;
}
