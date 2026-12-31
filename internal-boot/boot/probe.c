/* GPL-2.0-only. Read-only GA10x capture for the 3070 Ti headless port.
 * PCI config reads, BAR0 Mem.Read, PROM hash, loaded-image dumps only. */
#include <Uefi.h>
#include <Protocol/PciIo.h>
#include <Protocol/DriverBinding.h>
#include <Protocol/LoadedImage.h>
#include <Protocol/DevicePath.h>
#include <Protocol/GraphicsOutput.h>
#include <Protocol/SimpleFileSystem.h>
#include <IndustryStandard/Acpi.h>
#include "../unlock/sha256.h"
#include "probe.h"
#include "probe-pin.h"
#ifdef GU_PROBE_GENERIC
#include "probe-readonly-identities.h"
#include "../unlock/ga10x-family.h"
#include <Guid/SmBios.h>
#include <IndustryStandard/SmBios.h>
#endif
#ifdef GU_PROBE_PARENT_BASELINE
#include "probe-parent.h"
#if !defined(GU_PROBE_GENERIC) || !defined(GU_DIAGNOSTIC_ONLY) || !defined(GU_DIAGNOSTIC_PROBE) || defined(GU_FULL_UNLOCK) || defined(GU_EXPERIMENTAL_3090)
#error Parent baseline requires the generic read-only probe
#endif
#endif
#include "../unlock/machine-profile.h"

#if defined(GU_PROBE_EXPECTED_ID) != defined(GU_PROBE_EXPECTED_SUBSYSTEM)
#error Probe identity pins must be supplied together
#endif
#if defined(GU_PROBE_EXPECTED_ID) && (!defined(GU_PROBE_GENERIC) || !defined(GU_DIAGNOSTIC_ONLY) || !defined(GU_DIAGNOSTIC_PROBE) || defined(GU_PROBE_AUTO_BUS) || defined(GU_FULL_UNLOCK) || defined(GU_CONSOLE_PREPARE) || defined(GU_EXPERIMENTAL_3090))
#error Probe identity pins require an explicit-bus generic diagnostic only
#endif

#if defined(GU_PROBE_DUMP_PROM) && (!defined(GU_DIAGNOSTIC_ONLY) || !defined(GU_DIAGNOSTIC_PROBE) || !defined(GU_USB_MEDIA) || defined(GU_FULL_UNLOCK) || defined(GU_EXPERIMENTAL_3090))
#error GU_PROBE_DUMP_PROM is only for the observation-only diagnostic image
#endif
#if defined(GU_PROBE_GENERIC) || defined(GU_PROBE_DUMP_PROM) || defined(GU_PROFILE_H610M_3060) || defined(GU_PROFILE_PROBE_H610M_3060) || (defined(GU_DIAGNOSTIC_ONLY) && defined(GU_USB_MEDIA))
#define GU_CHECKED_PROBE 1
#endif
#if defined(GU_PROBE_DUMP_PROM) || defined(GU_PROFILE_H610M_3060) || defined(GU_PROFILE_PROBE_H610M_3060) || (defined(GU_DIAGNOSTIC_ONLY) && defined(GU_USB_MEDIA))
#define GU_PROBE_PRESERVE_CAPTURE 1
#endif
/* Auto discovery is restricted to the profile-less read-only probe. An explicit
 * bus remains a constraint, never a fallback to a different target. */
#if defined(GU_PROBE_AUTO_BUS) && (!defined(GU_PROBE_GENERIC) || !defined(GU_DIAGNOSTIC_ONLY) || !defined(GU_DIAGNOSTIC_PROBE) || defined(GU_PROBE_BUS) || defined(GU_FULL_UNLOCK) || defined(GU_EXPERIMENTAL_3090))
#error GU_PROBE_AUTO_BUS requires an unconstrained generic read-only diagnostic probe
#endif
#ifndef GU_PROBE_BUS
#define GU_PROBE_BUS 1U
#endif
#if GU_PROBE_BUS < 1U || GU_PROBE_BUS > 255U
#error GU_PROBE_BUS must be between 1 and 255
#endif
#if defined(GU_PROBE_BUS) && !defined(GU_DIAGNOSTIC_ONLY) && GU_PROBE_BUS != 1U
#error A non-default GU_PROBE_BUS is only for the read-only diagnostic probe
#endif

VOID Text(CAPTURE *c,const char *s);
VOID Hex(CAPTURE *c,UINT64 v,UINTN digits);
VOID End(CAPTURE *c);
VOID Problem(CAPTURE *c,const char *where,EFI_STATUS s);

#ifdef GU_PROBE_GENERIC
/* Profile-less probe for a new machine: every NVIDIA display controller
 * (vendor 0x10de, class 0x03) is recorded. Read-only diagnostic builds only. */
#if !defined(GU_DIAGNOSTIC_ONLY) || !defined(GU_DIAGNOSTIC_PROBE) || defined(GU_FULL_UNLOCK) || defined(GU_EXPERIMENTAL_3090)
#error GU_PROBE_GENERIC is a read-only diagnostic build only
#endif
#define GU_SMBIOS_MAX_TABLE (4U * 1024U * 1024U)
static BOOLEAN SmbiosGuidEqual(const EFI_GUID *a,const EFI_GUID *b) {
  return a && b && a->Data1==b->Data1 && a->Data2==b->Data2 && a->Data3==b->Data3 &&
    a->Data4[0]==b->Data4[0] && a->Data4[1]==b->Data4[1] &&
    a->Data4[2]==b->Data4[2] && a->Data4[3]==b->Data4[3] &&
    a->Data4[4]==b->Data4[4] && a->Data4[5]==b->Data4[5] &&
    a->Data4[6]==b->Data4[6] && a->Data4[7]==b->Data4[7];
}
static UINT16 SmbiosRead16(const UINT8 *p) {
  return (UINT16)(p[0]|((UINT16)p[1]<<8));
}
static UINT32 SmbiosRead32(const UINT8 *p) {
  return (UINT32)p[0]|((UINT32)p[1]<<8)|((UINT32)p[2]<<16)|((UINT32)p[3]<<24);
}
static UINT64 SmbiosRead64(const UINT8 *p) {
  return (UINT64)SmbiosRead32(p)|((UINT64)SmbiosRead32(p+4)<<32);
}
static BOOLEAN SmbiosChecksum(const UINT8 *p,UINTN n) {
  UINT8 sum=0;for(UINTN i=0;i<n;i++)sum=(UINT8)(sum+p[i]);return sum==0;
}
static BOOLEAN SmbiosAnchor(const UINT8 *p,const char *s,UINTN n) {
  for(UINTN i=0;i<n;i++)if(p[i]!=(UINT8)s[i])return FALSE;
  return TRUE;
}
static BOOLEAN SmbiosTable(const VOID *entry,BOOLEAN v3,const UINT8 **table,UINTN *bytes) {
  const UINT8 *e=entry;UINTN length;
  if(!e)return FALSE;
  if(v3) {
    length=e[6];if(!SmbiosAnchor(e,"_SM3_",5)||length!=0x18||!SmbiosChecksum(e,length))return FALSE;
    UINT32 max=SmbiosRead32(e+12);UINT64 address=SmbiosRead64(e+16);
    if(!address||max<4||max>GU_SMBIOS_MAX_TABLE)return FALSE;
    *table=(const UINT8 *)(UINTN)address;*bytes=max;return TRUE;
  }
  length=e[5];if(!SmbiosAnchor(e,"_SM_",4)||length!=0x1f||!SmbiosAnchor(e+16,"_DMI_",5)||
     !SmbiosChecksum(e,length)||!SmbiosChecksum(e+0x10,0x0f))return FALSE;
  UINT32 address=SmbiosRead32(e+24);UINTN tableLength=SmbiosRead16(e+22);
  if(!address||tableLength<4||tableLength>GU_SMBIOS_MAX_TABLE)return FALSE;
  *table=(const UINT8 *)(UINTN)address;*bytes=tableLength;return TRUE;
}
static BOOLEAN SmbiosString(const UINT8 *r,UINTN remaining,UINT8 index,const UINT8 **value,UINTN *length) {
  if(!r||remaining<5||r[1]<4||index==0||(UINTN)r[1]>=remaining)return FALSE;
  UINTN at=r[1];
  for(UINTN n=1;n<index;n++) {
    while(at<remaining&&r[at])at++;
    if(at>=remaining)return FALSE;
    at++;
  }
  if(at>=remaining||!r[at])return FALSE;
  UINTN start=at;while(at<remaining&&r[at])at++;
  if(at>=remaining)return FALSE;
  *value=r+start;*length=at-start;return TRUE;
}
static UINTN SmbiosNext(const UINT8 *r,UINTN remaining) {
  if(!r||remaining<5||r[1]<4||(UINTN)r[1]+1>=remaining)return 0;
  UINTN at=r[1];while(at+1<remaining) {
    if(!r[at]&&!r[at+1])return at+2;
    at++;
  }
  return 0;
}
static VOID SmbiosQuoted(CAPTURE *c,const char *key,const UINT8 *value,UINTN length) {
  Text(c,key);Text(c,"=\"");
  for(UINTN i=0;i<length;i++) {
    UINT8 ch=value[i];
    if(ch=='"'||ch=='\\')Text(c,"\\");
    if(ch>=0x20&&ch<0x7f) { char one[2]={(char)ch,0};Text(c,one); }
    else Text(c,"?");
  }
  Text(c,"\"");End(c);
}
static VOID ProbeSmbios(CAPTURE *c,EFI_SYSTEM_TABLE *t) {
  if(!t||!t->ConfigurationTable||!t->NumberOfTableEntries)return;
  static const EFI_GUID SmbiosGuid=SMBIOS_TABLE_GUID,Smbios3Guid=SMBIOS3_TABLE_GUID;
  const UINT8 *table=NULL;UINTN bytes=0;
  for(UINTN i=0;i<t->NumberOfTableEntries&&!table;i++) {
    const EFI_CONFIGURATION_TABLE *e=&t->ConfigurationTable[i];
    if(e->VendorTable&&SmbiosGuidEqual(&e->VendorGuid,&Smbios3Guid))SmbiosTable(e->VendorTable,TRUE,&table,&bytes);
  }
  for(UINTN i=0;i<t->NumberOfTableEntries&&!table;i++) {
    const EFI_CONFIGURATION_TABLE *e=&t->ConfigurationTable[i];
    if(e->VendorTable&&SmbiosGuidEqual(&e->VendorGuid,&SmbiosGuid))SmbiosTable(e->VendorTable,FALSE,&table,&bytes);
  }
  if(!table)return;
  const UINT8 *biosValue=NULL;UINTN biosLength=0;
  const UINT8 *boardValue[4]={0};UINTN boardLength[4]={0};UINTN boardCount=0;
  UINTN at=0;BOOLEAN complete=FALSE;
  while(at+4<=bytes) {
    const UINT8 *r=table+at;UINT8 type=r[0],formatted=r[1];
    if(type==127) { if(formatted==4)complete=TRUE;break; }
    if(formatted<4||formatted>bytes-at)break;
    UINTN next=SmbiosNext(r,bytes-at);if(!next)break;
    if(type==0&&!biosValue&&formatted>5) {
      const UINT8 *value=NULL;UINTN length=0;
      if(SmbiosString(r,bytes-at,r[5],&value,&length)&&length<GU_GA10X_MAX_BIOS_VERSION) {
        biosValue=value;biosLength=length;
      }
    } else if(type==2&&boardCount<sizeof(boardValue)/sizeof(boardValue[0])&&formatted>5) {
      const UINT8 *value=NULL;UINTN length=0;
      if(SmbiosString(r,bytes-at,r[5],&value,&length)&&length<GU_GA10X_MAX_BOARD_PRODUCT) {
        boardValue[boardCount]=value;boardLength[boardCount]=length;boardCount++;
      }
    }
    at+=next;
  }
  if(!complete) {
    Text(c,"smbios status=malformed");End(c);return;
  }
  if(biosValue)SmbiosQuoted(c,"smbios-bios version",biosValue,biosLength);
  for(UINTN i=0;i<boardCount;i++)SmbiosQuoted(c,"smbios-board product",boardValue[i],boardLength[i]);
}
static BOOLEAN ProbeTarget(EFI_PCI_IO_PROTOCOL *io,UINT32 id) {
  UINT32 cls=0;
  return (id&0xffffU)==0x10deU && io->Pci.Read(io,EfiPciIoWidthUint32,8,1,&cls)==EFI_SUCCESS && (cls>>24)==3;
}
#else
static BOOLEAN ProbeTarget(EFI_PCI_IO_PROTOCOL *io,UINT32 id) {(void)io;return id==GU_BOARD_ID;}
#endif
static EFI_GUID PciGuidL=EFI_PCI_IO_PROTOCOL_GUID;
static EFI_GUID BindGuidL=EFI_DRIVER_BINDING_PROTOCOL_GUID;
static EFI_GUID ImgGuidL=EFI_LOADED_IMAGE_PROTOCOL_GUID;
static EFI_GUID PathGuidL=EFI_DEVICE_PATH_PROTOCOL_GUID;
static EFI_GUID GopGuidL=EFI_GRAPHICS_OUTPUT_PROTOCOL_GUID;
static EFI_SYSTEM_TABLE *SysT;
static UINTN DumpIndex;
static CHAR16 ImgPrefix[]=L"\\RTX3090-UNLOCK\\IMG";

#ifdef GU_PROBE_PRESERVE_CAPTURE
/* No CREATE flag until absence was confirmed. Never replace an earlier capture.
 * Repeated boots require the operator to archive the complete capture set. */
static BOOLEAN NewDump(CAPTURE *c,EFI_FILE_PROTOCOL *root,CHAR16 *name) {
  EFI_FILE_PROTOCOL *prior=NULL;
  EFI_STATUS s=root->Open(root,&prior,name,EFI_FILE_MODE_READ,0);
  if(s==EFI_NOT_FOUND && !prior)return TRUE;
  if(s==EFI_SUCCESS && prior && prior!=root && prior->Close)prior->Close(prior);
  Problem(c,"dump-exists-or-unreadable",s==EFI_SUCCESS?EFI_ALREADY_STARTED:s);
  return FALSE;
}
#endif

static VOID PH(CAPTURE *c,const char *s,UINT64 v){Text(c,s);Hex(c,v,16);End(c);}

static VOID DumpPath(CAPTURE *c,const EFI_DEVICE_PATH_PROTOCOL *p,UINTN bound) {
  if(!p){Text(c,"img path absent");End(c);return;}
  UINTN at=0;
  for(UINTN nodes=0;nodes<64 && at+4<=bound;nodes++) {
    const UINT8 *b=(const VOID *)p;UINTN n=b[2]+((UINTN)b[3]<<8);
    if(n<4||n>bound-at){Problem(c,"img-path-len",EFI_COMPROMISED_DATA);return;}
    Text(c,"img-path-node raw=");for(UINTN j=0;j<n;j++)Hex(c,b[j],2);End(c);
    at+=n;p=(const VOID *)(b+n);
    if(b[0]==END_DEVICE_PATH_TYPE&&b[1]==END_ENTIRE_DEVICE_PATH_SUBTYPE)return;
  }
}

static VOID DumpImage(CAPTURE *c,EFI_FILE_PROTOCOL *root,EFI_HANDLE img) {
  EFI_LOADED_IMAGE_PROTOCOL *li=NULL;
  if(SysT->BootServices->HandleProtocol(img,&ImgGuidL,(VOID **)&li)!=EFI_SUCCESS||!li)return;
  PH(c,"img base=0x",(UINTN)li->ImageBase);
  PH(c,"img size=0x",li->ImageSize);
  PH(c,"img code-type=0x",li->ImageCodeType);
  DumpPath(c,li->FilePath,4096);
  if(!li->ImageBase||!li->ImageSize||li->ImageSize>4U*1024U*1024U)return;
  if(DumpIndex>=100){Problem(c,"img-count",EFI_BAD_BUFFER_SIZE);return;}
  CHAR16 name[40];UINTN i=DumpIndex++,k=0;
  Text(c,"img dump index=");Hex(c,i,4);End(c);
  while(ImgPrefix[k])name[k]=ImgPrefix[k],k++;
  name[k++]=(CHAR16)('0'+(i/10)%10);name[k++]=(CHAR16)('0'+i%10);
  name[k++]='.';name[k++]='B';name[k++]='I';name[k++]='N';name[k]=0;
#ifdef GU_PROBE_PRESERVE_CAPTURE
  if(!NewDump(c,root,name))return;
#endif
  EFI_FILE_PROTOCOL *f=NULL;
  EFI_STATUS s=root->Open(root,&f,name,EFI_FILE_MODE_READ|EFI_FILE_MODE_WRITE|EFI_FILE_MODE_CREATE,0);
  if(s!=EFI_SUCCESS||!f){Problem(c,"img-open",s);return;}
  if(!f->Write || !f->Close){Problem(c,"img-file-methods",EFI_UNSUPPORTED);return;}
  UINTN n=li->ImageSize;s=f->Write(f,&n,li->ImageBase);
  if(s!=EFI_SUCCESS||n!=li->ImageSize)Problem(c,"img-write",s==EFI_SUCCESS?EFI_END_OF_FILE:s);
  if(!f->Flush || f->Flush(f)!=EFI_SUCCESS)Problem(c,"img-flush",EFI_DEVICE_ERROR);
  if(f->Close(f)!=EFI_SUCCESS)Problem(c,"img-close",EFI_DEVICE_ERROR);
}

static VOID ProbeCaps(CAPTURE *c,EFI_PCI_IO_PROTOCOL *io) {
  UINT32 v=0;UINT8 off=0;
  if(io->Pci.Read(io,EfiPciIoWidthUint8,0x34,1,&off)!=EFI_SUCCESS){Problem(c,"cap-ptr",EFI_DEVICE_ERROR);return;}
  for(UINTN i=0;i<48 && off>=0x40 && !(off&3);i++) {
    UINT8 id=0,next=0;
    if(io->Pci.Read(io,EfiPciIoWidthUint8,off,1,&id)!=EFI_SUCCESS)break;
    if(io->Pci.Read(io,EfiPciIoWidthUint8,off+1,1,&next)!=EFI_SUCCESS)break;
    PH(c,"cap off=0x",off);PH(c,"cap id=0x",id);PH(c,"cap next=0x",next);
    if(io->Pci.Read(io,EfiPciIoWidthUint32,off,1,&v)==EFI_SUCCESS){PH(c,"cap dword0=0x",v);}
    if(io->Pci.Read(io,EfiPciIoWidthUint32,off+4,1,&v)==EFI_SUCCESS){PH(c,"cap dword1=0x",v);}
    if(io->Pci.Read(io,EfiPciIoWidthUint32,off+8,1,&v)==EFI_SUCCESS){PH(c,"cap dword2=0x",v);}
    if(id==0x10){
      if(io->Pci.Read(io,EfiPciIoWidthUint32,off+12,1,&v)==EFI_SUCCESS)PH(c,"pcie dword3=0x",v);
      if(io->Pci.Read(io,EfiPciIoWidthUint32,off+16,1,&v)==EFI_SUCCESS)PH(c,"pcie dword4=0x",v);
      if(io->Pci.Read(io,EfiPciIoWidthUint32,off+20,1,&v)==EFI_SUCCESS)PH(c,"pcie dword5=0x",v);
    }
    if(!next||next==off)break;off=next;
  }
}

/* Host-test fixture only: the same PROM bytes that were hashed, never parsed here. */
#if defined(GU_PROBE_GENERIC) || defined(GU_PROBE_DUMP_PROM)
static VOID DumpProm(CAPTURE *c,EFI_FILE_PROTOCOL *root,UINT8 *page) {
#ifdef GU_PROBE_PRESERVE_CAPTURE
  if(!NewDump(c,root,L"\\RTX3090-UNLOCK\\PROM.BIN"))return;
#endif
  EFI_FILE_PROTOCOL *f=NULL;
  EFI_STATUS s=root->Open(root,&f,L"\\RTX3090-UNLOCK\\PROM.BIN",EFI_FILE_MODE_READ|EFI_FILE_MODE_WRITE|EFI_FILE_MODE_CREATE,0);
  if(s!=EFI_SUCCESS||!f){Problem(c,"prom-open",s);return;}
  if(!f->Write || !f->Close){Problem(c,"prom-file-methods",EFI_UNSUPPORTED);return;}
  UINTN n=0x100000;s=f->Write(f,&n,page);
  if(s!=EFI_SUCCESS||n!=0x100000)Problem(c,"prom-write",s==EFI_SUCCESS?EFI_END_OF_FILE:s);
  else{Text(c,"prom dump=PROM.BIN");End(c);}
  if(!f->Flush || f->Flush(f)!=EFI_SUCCESS)Problem(c,"prom-flush",EFI_DEVICE_ERROR);
  if(f->Close(f)!=EFI_SUCCESS)Problem(c,"prom-close",EFI_DEVICE_ERROR);
}
#endif

#ifdef GU_CHECKED_PROBE
/* Inventory never implies permission to read another GPU's register map.
 * Generic reads accept the desktop RTX 30 capture allowlist in
 * probe-readonly-identities.h; named probes pin their own
 * PCI/subsystem and require the same 16 MiB, MEM1/BME0 resource envelope.
 * All allocation/protocol calls finish before the final identity/config recheck. */
static BOOLEAN ProbeEnvelope(CAPTURE *c,EFI_PCI_IO_PROTOCOL *io,const UINT32 *cfg) {
#ifdef GU_PROBE_GENERIC
#define GU_PROBE_MATCH_DEVICE(id) || cfg[0]==(id)
#ifdef GU_PROBE_EXPECTED_ID
  /* Exact-pinned read-only research. Any allowlisted desktop RTX 30 identity
   * may be captured through an explicit compile-time target, including the
   * RTX 3080 10GB LHR 0x221610de already proven by the B760M profile. This expands
   * read-only capture only: it is not profile, write or local-envelope admission,
   * and the runtime bus/resource/ownership guards below still precede MMIO. */
  BOOLEAN identity=FALSE
    GU_GA10X_DESKTOP_READONLY_IDS(GU_PROBE_MATCH_DEVICE);
  /* Additional restriction only: the exact device/subsystem pins still apply. */
  identity=identity && cfg[0]==GU_PROBE_EXPECTED_ID && cfg[11]==GU_PROBE_EXPECTED_SUBSYSTEM;
#else
  /* Unpinned generic builds auto-discover the same shared desktop allowlist,
   * including the RTX 3080 10GB LHR identity. */
  BOOLEAN identity=FALSE GU_GA10X_DESKTOP_READONLY_IDS(GU_PROBE_MATCH_DEVICE);
#endif
#undef GU_PROBE_MATCH_DEVICE
#else
  BOOLEAN identity=cfg[0]==GU_BOARD_ID && cfg[11]==GU_BOARD_SUBSYSTEM;
#ifdef GU_BAR0_BASE
  if(cfg[4]!=(UINT32)GU_BAR0_BASE)identity=FALSE;
#endif
#endif
  if(!identity || cfg[2]!=0x030000a1U ||
     (cfg[1]&6U)!=2U || !cfg[4] || (cfg[4]&0xffffffU) || !io->GetBarAttributes || !io->Mem.Read)return FALSE;
  VOID *raw=NULL;
  EFI_FREE_POOL release=c->Table->BootServices->FreePool;
  if(!release)return FALSE;
  EFI_STATUS s=io->GetBarAttributes(io,0,NULL,&raw);
  BOOLEAN good=FALSE;
  if(s==EFI_SUCCESS && raw) {
    const EFI_ACPI_ADDRESS_SPACE_DESCRIPTOR *d=raw;
    const UINT8 *end=(const UINT8 *)(d+1);
    good=d->Desc==ACPI_ADDRESS_SPACE_DESCRIPTOR && d->Len==sizeof(*d)-3 && !d->ResType &&
      d->AddrSpaceGranularity==32 && d->AddrRangeMin==cfg[4] && d->AddrLen==0x1000000 &&
      !d->AddrTranslationOffset && (d->AddrRangeMax==(UINT64)cfg[4]+0xffffff || d->AddrRangeMax==0xffffff) &&
      end[0]==ACPI_END_TAG_DESCRIPTOR;
    if(good) {
      UINT8 sum=0;for(UINTN j=0;j<sizeof(*d)+2;j++)sum=(UINT8)(sum+((const UINT8 *)d)[j]);
      if(end[1] && sum)good=FALSE;
    }
    if(good) {
      UINT8 observed[sizeof(*d)+2];
      for(UINTN j=0;j<sizeof(observed);j++)observed[j]=((const UINT8 *)d)[j];
      Text(c,"pci-bar0-resource raw=");
      for(UINTN j=0;j<sizeof(observed);j++)Hex(c,observed[j],2);
      End(c);
    }
  }
  if(raw && release(raw)!=EFI_SUCCESS)good=FALSE;
  return good;
}
static BOOLEAN ProbeUnchanged(CAPTURE *c,EFI_HANDLE handle,EFI_PCI_IO_PROTOCOL *io,const UINT32 *cfg,UINTN expectedSegment,UINTN expectedBus) {
  EFI_PCI_IO_PROTOCOL *current=NULL;UINTN seg=~(UINTN)0,bus=~(UINTN)0,dev=~(UINTN)0,fun=~(UINTN)0;UINT32 now[64];
  /* Every byte differs from its expected value; successful short output cannot
   * reuse a preceding snapshot or accidentally match a zero BDF field. */
  for(UINTN j=0;j<64;j++)now[j]=~cfg[j];
  if(!io || !c->Table->BootServices || !c->Table->BootServices->HandleProtocol ||
     c->Table->BootServices->HandleProtocol(handle,&PciGuidL,(VOID **)&current)!=EFI_SUCCESS || current!=io ||
     !io->GetLocation || io->GetLocation(io,&seg,&bus,&dev,&fun)!=EFI_SUCCESS || seg!=expectedSegment || bus!=expectedBus || dev || fun ||
     !io->Pci.Read || io->Pci.Read(io,EfiPciIoWidthUint32,0,64,now)!=EFI_SUCCESS)return FALSE;
  for(UINTN j=0;j<64;j++)if(now[j]!=cfg[j])return FALSE;
  return TRUE;
}
#endif
static VOID ProbeBar(CAPTURE *c,EFI_PCI_IO_PROTOCOL *io,UINT32 bar,EFI_FILE_PROTOCOL *root,
                     EFI_HANDLE handle,const UINT32 *cfg,UINTN expectedSegment,UINTN expectedBus) {
  static const UINT32 offs[]={
    0x000000,0x108154,0x108170,0x108180,0x108354,
    0x118128,0x118234,0x110100,0x1183a4,0x1fa828,
    0x8219c0,0x822804,0x823804,0x82381c,0x823820,0x824140
  };
  UINT8 *page=NULL;EFI_STATUS s;
#ifdef GU_CHECKED_PROBE
#ifdef GU_PROBE_EXPECTED_ID
  if(expectedSegment!=0){Problem(c,"probe-segment-pin",EFI_UNSUPPORTED);return;}
#endif
  GU_PROBE_PIN pin;
  if(!GuProbeTakePin(c,io,&pin)){Problem(c,"probe-capabilities",EFI_NOT_READY);return;}
  if(!ProbeEnvelope(c,io,cfg)){Problem(c,"probe-unreviewed-envelope",EFI_UNSUPPORTED);return;}
  if(!GuProbePinSame(c,&pin)){Problem(c,"probe-capabilities-changed",EFI_NOT_READY);return;}
  s=pin.Allocate(EfiBootServicesData,0x100000,(VOID **)&page);
  if(s!=EFI_SUCCESS || !page){if(page)pin.Free(page);Problem(c,"prom-alloc",s==EFI_SUCCESS?EFI_OUT_OF_RESOURCES:s);return;}
  if(!GuProbePinSame(c,&pin)){pin.Free(page);Problem(c,"probe-capabilities-changed",EFI_NOT_READY);return;}
  /* The release's CapturePermit requires the PciIo attribute cache to match the raw IO/MEM/BME
   * command bits. Record it here, read-only (Get only), so a local profile can be refused before
   * any release instead of stopping mid-release. A protocol call, so it precedes the recheck. */
  UINT64 pciAttributes=0;
  EFI_STATUS attributesStatus=io->Attributes?io->Attributes(io,EfiPciIoAttributeOperationGet,0,&pciAttributes):EFI_UNSUPPORTED;
  if(!GuProbePinSame(c,&pin) || !ProbeUnchanged(c,handle,io,cfg,expectedSegment,expectedBus) || !GuProbePinSame(c,&pin)) {
    pin.Free(page);Problem(c,"probe-identity-changed",EFI_NOT_READY);return;
  }
#else
  (void)handle;(void)cfg;(void)expectedSegment;(void)expectedBus;
#endif
#ifdef GU_CHECKED_PROBE
  UINT32 values[sizeof(offs)/sizeof(offs[0])];
  EFI_STATUS statuses[sizeof(offs)/sizeof(offs[0])];
  /* No logging, file I/O, allocation or other firmware-service call between
   * the final raw-state check and this bounded MMIO batch. Log afterwards. */
  for(UINTN i=0;i<sizeof(offs)/sizeof(offs[0]);i++) {
    values[i]=0xdeadbeef;
    statuses[i]=io->Mem.Read(io,EfiPciIoWidthUint32,0,offs[i],1,&values[i]);
  }
  s=EFI_SUCCESS;
  for(UINTN i=0;i<0x100000/4 && s==EFI_SUCCESS;i++)
    s=io->Mem.Read(io,EfiPciIoWidthUint32,0,0x300000+i*4,1,((UINT32*)page)+i);
  EFI_STATUS promStatus=s;
#endif
  Text(c,"probe-bar0 base=0x");Hex(c,bar,16);End(c);
#ifdef GU_CHECKED_PROBE
  Text(c,"pci-attributes status=0x");Hex(c,attributesStatus,16);Text(c," value=0x");Hex(c,pciAttributes,16);End(c);
#endif
  for(UINTN i=0;i<sizeof(offs)/sizeof(offs[0]);i++) {
    UINT32 v=0xdeadbeef;
#ifdef GU_CHECKED_PROBE
    EFI_STATUS s=statuses[i];v=values[i];
#else
    EFI_STATUS s=io->Mem.Read(io,EfiPciIoWidthUint32,0,offs[i],1,&v);
#endif
    Text(c,"mmio off=0x");Hex(c,offs[i],8);Text(c," status=0x");Hex(c,s,16);Text(c," value=0x");Hex(c,v,8);End(c);
  }
  UINT8 digest[32];
#ifndef GU_CHECKED_PROBE
  s=c->Table->BootServices->AllocatePool(EfiBootServicesData,0x100000,(VOID **)&page);
#else
  s=EFI_SUCCESS;
#endif
  if(s==EFI_SUCCESS && page) {
#ifndef GU_CHECKED_PROBE
    for(UINTN i=0;i<0x100000/4 && s==EFI_SUCCESS;i++)
      s=io->Mem.Read(io,EfiPciIoWidthUint32,0,0x300000+i*4,1,((UINT32*)page)+i);
#else
    s=promStatus;
#endif
    if(s==EFI_SUCCESS) {
      GuSha256(page,0x100000,digest);
      Text(c,"prom sha256=");for(UINTN i=0;i<32;i++)Hex(c,digest[i],2);End(c);
#if defined(GU_PROBE_GENERIC) || defined(GU_PROBE_DUMP_PROM)
      if(root)DumpProm(c,root,page);else Problem(c,"prom-dump-volume",EFI_NOT_FOUND);
#else
      (void)root; /* Reviewed fixed-profile diagnostics remain hash-only. */
#endif
    } else { Problem(c,"prom-read",s); }
#ifdef GU_CHECKED_PROBE
    if(pin.Free(page)!=EFI_SUCCESS)Problem(c,"prom-free",EFI_DEVICE_ERROR);
#else
    if(c->Table->BootServices->FreePool(page)!=EFI_SUCCESS)Problem(c,"prom-free",EFI_DEVICE_ERROR);
#endif
  } else Problem(c,"prom-alloc",s==EFI_SUCCESS?EFI_OUT_OF_RESOURCES:s);
}

static VOID ProbeDrivers(CAPTURE *c,EFI_FILE_PROTOCOL *root) {
  EFI_HANDLE *hs=NULL;UINTN n=0;
  if(SysT->BootServices->LocateHandleBuffer(ByProtocol,&BindGuidL,NULL,&n,&hs)!=EFI_SUCCESS||!hs)return;
  Text(c,"driver-bindings=");Hex(c,n,8);End(c);
  for(UINTN i=0;i<n && c->Io==EFI_SUCCESS;i++) {
    EFI_DRIVER_BINDING_PROTOCOL *d=NULL;
    if(SysT->BootServices->HandleProtocol(hs[i],&BindGuidL,(VOID **)&d)!=EFI_SUCCESS||!d)continue;
    Text(c,"binding handle=0x");Hex(c,(UINTN)hs[i],12);Text(c," image=0x");Hex(c,(UINTN)d->ImageHandle,12);
    Text(c," version=0x");Hex(c,d->Version,8);Text(c," stop=0x");Hex(c,(UINTN)d->Stop,12);End(c);
    if(d->ImageHandle)DumpImage(c,root,d->ImageHandle);
  }
  SysT->BootServices->FreePool(hs);
}

static VOID ProbeGops(CAPTURE *c) {
  EFI_HANDLE *hs=NULL;UINTN n=0;
  EFI_STATUS s=SysT->BootServices->LocateHandleBuffer(ByProtocol,&GopGuidL,NULL,&n,&hs);
  if(s==EFI_NOT_FOUND){Text(c,"gops=0");End(c);return;}
  if(s!=EFI_SUCCESS||!hs){Problem(c,"gop-enum",s);return;}
  Text(c,"gops=");Hex(c,n,4);End(c);
  for(UINTN i=0;i<n;i++) {
    EFI_DEVICE_PATH_PROTOCOL *dp=NULL;
    EFI_STATUS ps=SysT->BootServices->HandleProtocol(hs[i],&PathGuidL,(VOID **)&dp);
    Text(c,"gop handle=0x");Hex(c,(UINTN)hs[i],12);
    Text(c," path-status=0x");Hex(c,ps,16);Text(c," has-path=");Hex(c,dp?1:0,1);End(c);
    DumpPath(c,dp,4096);
  }
  SysT->BootServices->FreePool(hs);
  Text(c,"console-out=0x");Hex(c,(UINTN)SysT->ConsoleOutHandle,12);
  Text(c," stderr=0x");Hex(c,(UINTN)SysT->StandardErrorHandle,12);
  Text(c," conin=0x");Hex(c,(UINTN)SysT->ConsoleInHandle,12);End(c);
}

EFI_STATUS GuProbeGpu(EFI_SYSTEM_TABLE *t,CAPTURE *c) {
  SysT=t;
  DumpIndex=0;
#ifdef GU_PROBE_PARENT_BASELINE
  /* A distinct diagnostic invocation owns a fresh observation, never a retry of
   * a correction transaction. Static storage keeps it off the firmware stack. */
  static GU_DS_CAPTURE parentObservation;parentObservation=(GU_DS_CAPTURE){0};
#endif
  EFI_FILE_PROTOCOL *root=c->DumpRoot;
  if(root && !root->Open){Problem(c,"dump-volume",EFI_INVALID_PARAMETER);root=NULL;}
  ProbeSmbios(c,t);
  EFI_BOOT_SERVICES *bs=t->BootServices;EFI_HANDLE *hs=NULL;UINTN n=0,found=0,cfgFailed=0;
  EFI_STATUS cfgError=EFI_SUCCESS;
  EFI_STATUS s=bs->LocateHandleBuffer(ByProtocol,&PciGuidL,NULL,&n,&hs);
  if(s!=EFI_SUCCESS||!hs){Problem(c,"pci-enum",s);return s;}
  if(n>1024){bs->FreePool(hs);Problem(c,"pci-count",EFI_BAD_BUFFER_SIZE);return EFI_BAD_BUFFER_SIZE;}
#ifdef GU_CHECKED_PROBE
  UINTN candidates=0;BOOLEAN inventoryOk=TRUE;
#ifdef GU_PROBE_GENERIC
  EFI_HANDLE targetHandle=NULL;EFI_PCI_IO_PROTOCOL *targetIo=NULL;
  UINT32 targetId=0,targetClass=0;UINTN targetSegment=0,targetBus=0;
  BOOLEAN targetValidated=FALSE;
#endif
  /* Count all display targets before any MMIO/PROM access. Multiple devices
   * cannot share a single PROM.BIN or be used to generate one local profile. */
  for(UINTN i=0;i<n;i++) {
    EFI_PCI_IO_PROTOCOL *io=NULL;UINT32 id=0,cls=0;
    if(bs->HandleProtocol(hs[i],&PciGuidL,(VOID **)&io)!=EFI_SUCCESS || !io || !io->Pci.Read ||
       io->Pci.Read(io,EfiPciIoWidthUint32,0,1,&id)!=EFI_SUCCESS){inventoryOk=FALSE;continue;}
    if((id&0xffffU)!=0x10deU)continue;
    if(io->Pci.Read(io,EfiPciIoWidthUint32,8,1,&cls)!=EFI_SUCCESS){inventoryOk=FALSE;continue;}
    if((cls>>24)!=3)continue;
    candidates++;
#ifdef GU_PROBE_GENERIC
    UINTN seg=0,bus=0,dev=0,fun=0;
    if(!io->GetLocation || io->GetLocation(io,&seg,&bus,&dev,&fun)!=EFI_SUCCESS ||
       seg>0xffffU || !bus || bus>255 || dev || fun){inventoryOk=FALSE;continue;}
#ifndef GU_PROBE_AUTO_BUS
    if(bus!=GU_PROBE_BUS){inventoryOk=FALSE;continue;}
#endif
    targetHandle=hs[i];targetIo=io;targetId=id;targetClass=cls;targetSegment=seg;targetBus=bus;
#endif
  }
  if(!inventoryOk || candidates!=1)Problem(c,"probe-inventory",EFI_UNSUPPORTED);
#endif
  Text(c,"probe-pci-handles=");Hex(c,n,8);End(c);
  for(UINTN i=0;i<n && c->Io==EFI_SUCCESS;i++) {
    EFI_PCI_IO_PROTOCOL *io=NULL;UINT32 id=0;
    if(bs->HandleProtocol(hs[i],&PciGuidL,(VOID **)&io)!=EFI_SUCCESS||!io)continue;
    if(!io->Pci.Read || !io->GetLocation){Problem(c,"pci-methods",EFI_UNSUPPORTED);continue;}
    if(io->Pci.Read(io,EfiPciIoWidthUint32,0,1,&id)!=EFI_SUCCESS)continue;
    if(!ProbeTarget(io,id))continue;
    found++;
    UINTN seg=0,bus=0,dev=0,fun=0;
    EFI_STATUS locationStatus=io->GetLocation(io,&seg,&bus,&dev,&fun);
    if(locationStatus==EFI_SUCCESS) {
      Text(c,"probe-target seg=0x");Hex(c,seg,4);Text(c," bus=0x");Hex(c,bus,4);
      Text(c," dev=0x");Hex(c,dev,4);Text(c," fun=0x");Hex(c,fun,4);End(c);
    }
    UINT32 cfg[64];
    for(UINTN j=0;j<64;j++)cfg[j]=0xa5a5a5a5U;
    s=io->Pci.Read(io,EfiPciIoWidthUint32,0,64,cfg);
    PH(c,"cfg256 status=0x",s);
    if(s!=EFI_SUCCESS) {
      /* The BAR base, subsystem id, capability walk and PROM hash all derive
       * from this read. Firmware may return an error after writing part of the
       * buffer, so cfg holds no trustworthy value: record the failure and skip
       * every dependent capture for this device. */
      Problem(c,"cfg256",s);cfgFailed++;
      if(cfgError==EFI_SUCCESS)cfgError=s;
      continue;
    }
    Text(c,"cfg dwords=");for(UINTN j=0;j<64;j++){Hex(c,cfg[j],8);Text(c," ");}End(c);
    UINT32 sub=0;io->Pci.Read(io,EfiPciIoWidthUint32,0x2c,1,&sub);PH(c,"subsystem=0x",sub);
    ProbeCaps(c,io);
    UINT32 bar=cfg[0x10/4]&~0xfU;
#ifdef GU_CHECKED_PROBE
    if(!inventoryOk || candidates!=1)continue;
#endif
    UINTN expectedSegment=0,expectedBus=GU_PROBE_BUS;
#ifdef GU_PROBE_GENERIC
    /* Bind this snapshot to the unique device inventoried before external log,
     * resource and allocation callbacks. No re-selection after a mismatch. */
    if(hs[i]!=targetHandle || io!=targetIo || id!=targetId || cfg[0]!=targetId || cfg[2]!=targetClass ||
       locationStatus!=EFI_SUCCESS || seg!=targetSegment || bus!=targetBus || dev || fun) {
      Problem(c,"probe-inventory-changed",EFI_NOT_READY);continue;
    }
    expectedBus=targetBus;
    expectedSegment=targetSegment;
    targetValidated=TRUE;
    const GU_GA10X_GPU_POLICY *policy=GuGa10xGpuPolicyForDevice(cfg[0]);
    if(policy) {
      Text(c,"gpu-policy name=");Text(c,policy->Name);
      Text(c," family=0x");Hex(c,policy->GpuFamily,2);End(c);
    }
#endif
#ifdef GU_CHECKED_PROBE
    GU_PROBE_PIN original;
    if(!GuProbeTakePin(c,io,&original)) {
      Problem(c,"probe-capabilities",EFI_NOT_READY);
      if(hs && bs->FreePool)bs->FreePool(hs);
      return EFI_COMPROMISED_DATA;
    }
#endif
#ifdef GU_PROBE_PARENT_BASELINE
    EFI_FREE_POOL release=bs->FreePool;
    EFI_STATUS parent=GuProbeParentBaseline(c,&parentObservation,hs[i],io,cfg,expectedSegment,expectedBus);
    if(parent==EFI_COMPROMISED_DATA) {
      Problem(c,"parent-baseline-capability-changed",EFI_NOT_READY);
      if(hs && release)release(hs);
      return EFI_COMPROMISED_DATA;
    }
    if(c->Io!=EFI_SUCCESS)break;
#endif
    if(bar)ProbeBar(c,io,bar,root,hs[i],cfg,expectedSegment,expectedBus);else Problem(c,"bar0",EFI_UNSUPPORTED);
#ifdef GU_CHECKED_PROBE
    if(!GuProbePinSame(c,&original)) {
      Problem(c,"probe-capabilities-changed",EFI_NOT_READY);if(hs)original.Free(hs);return EFI_COMPROMISED_DATA;
    }
#endif
  }
#ifdef GU_PROBE_GENERIC
  /* A selected target disappearing or turning non-display during the second
   * pass must not become a successful inventory-only capture. */
  if(inventoryOk && candidates==1 && !targetValidated)Problem(c,"probe-inventory-target-lost",EFI_NOT_READY);
#endif
  if(hs)bs->FreePool(hs);
  Text(c,"probe targets=");Hex(c,found,4);Text(c," cfg-incomplete=");Hex(c,cfgFailed,4);End(c);
  ProbeGops(c);
  if(root)ProbeDrivers(c,root);else Problem(c,"dump-volume",EFI_NOT_FOUND);
  /* Report a target that could not be captured rather than a clean success. */
  return found?cfgError:EFI_NOT_FOUND;
}
