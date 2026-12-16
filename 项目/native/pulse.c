// 桌面玉环 | 当前会话的活动时间和通知区域。只注册两组明确的快捷键。
#define WIN32_LEAN_AND_MEAN
#include "host.h"
#include "gdextension_interface.h"

static GDExtensionInterfaceGetProcAddress api;
static GDExtensionClassLibraryPtr library;
static GDExtensionVariantFromTypeConstructorFunc from_int;
static void *class_name, *base_name, *method_name, *empty_name, *empty_string;
#define FN(ty, key) ((GDExtensionInterface##ty)api(key))

static int64_t sample(void) {
    LASTINPUTINFO v = { .cbSize = sizeof(v) };
    return GetLastInputInfo(&v) ? (int64_t)v.dwTime : -1;
}
static void *desktop_name,*first_arg,*second_arg;
static GDExtensionTypeFromVariantConstructorFunc as_int;
static void call(void *u, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args,
                 GDExtensionInt n, GDExtensionVariantPtr ret, GDExtensionCallError *err) {
    if(u) {
        int64_t args64[2]={0};
        err->error=n==2?GDEXTENSION_CALL_OK:(n<2?GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS:GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS);
        if(n==2){as_int(&args64[0],(void*)args[0]);as_int(&args64[1],(void*)args[1]);}
        int64_t answer=n==2?desktop(args64[0],args64[1]):0;
        from_int(ret,&answer);return;
    }
    err->error = n ? GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS : GDEXTENSION_CALL_OK;
    int64_t t = n ? -1 : sample();
    from_int(ret, &t);
}
static void ptrcall(void *u, GDExtensionClassInstancePtr self, const GDExtensionConstTypePtr *args,
                    GDExtensionTypePtr ret) {
    *(int64_t *)ret = u ? desktop(*(int64_t*)args[0],*(int64_t*)args[1]) : sample();
}
static void no_instance(void *u, GDExtensionClassInstancePtr self) {}
static void init(void *ctx, GDExtensionInitializationLevel level) {
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    GDExtensionInterfaceStringNameNewWithUtf8Chars make_name =
        FN(StringNameNewWithUtf8Chars,"string_name_new_with_utf8_chars");
    make_name(&class_name, "YuhuanPulse");
    make_name(&base_name, "Object");
    make_name(&method_name, "last_activity");
    make_name(&empty_name,"");
    make_name(&desktop_name,"desktop");make_name(&first_arg,"operation");make_name(&second_arg,"value");
    as_int=FN(GetVariantToTypeConstructor,"get_variant_to_type_constructor")(GDEXTENSION_VARIANT_TYPE_INT);
    FN(StringNewWithUtf8Chars,"string_new_with_utf8_chars")(&empty_string, "");
    from_int = FN(GetVariantFromTypeConstructor,"get_variant_from_type_constructor")(GDEXTENSION_VARIANT_TYPE_INT);
    GDExtensionClassCreationInfo6 cls = {
        .is_abstract = 1, .is_exposed = 1, .free_instance_func = no_instance
    };
    FN(ClassdbRegisterExtensionClass6,"classdb_register_extension_class6")(library, &class_name, &base_name, &cls);
    GDExtensionPropertyInfo info = { .type = GDEXTENSION_VARIANT_TYPE_INT, .name = &empty_name,
        .class_name = &empty_name, .hint_string = &empty_string, .usage = 6 };
    GDExtensionClassMethodInfo m = { .name = &method_name, .call_func = call, .ptrcall_func = ptrcall,
        .method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT | GDEXTENSION_METHOD_FLAG_STATIC, 
        .has_return_value = 1, .return_value_info = &info };
    FN(ClassdbRegisterExtensionClassMethod,"classdb_register_extension_class_method")(library, &class_name, &m);
    GDExtensionPropertyInfo params[2]={info,info};
    params[0].name=&first_arg;params[1].name=&second_arg;
    GDExtensionClassMethodArgumentMetadata meta[2]={0};
    m.name=&desktop_name;m.method_userdata=&desktop_name;m.argument_count=2;
    m.arguments_info=params;m.arguments_metadata=meta;
    FN(ClassdbRegisterExtensionClassMethod,"classdb_register_extension_class_method")(library, &class_name, &m);
}
static void destroy(void *ctx, GDExtensionInitializationLevel level) {
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    FN(ClassdbUnregisterExtensionClass,"classdb_unregister_extension_class")(library, &class_name);
    GDExtensionInterfaceVariantGetPtrDestructor release = FN(VariantGetPtrDestructor,"variant_get_ptr_destructor");
    GDExtensionPtrDestructor drop = release(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
    tray_stop();drop(&desktop_name);drop(&first_arg);drop(&second_arg);
    drop(&method_name); drop(&class_name); drop(&base_name); drop(&empty_name);
    release(GDEXTENSION_VARIANT_TYPE_STRING)(&empty_string);
}
__declspec(dllexport) GDExtensionBool yuhuan_init(GDExtensionInterfaceGetProcAddress p,
    GDExtensionClassLibraryPtr lib, GDExtensionInitialization *i) {
    api=p; library=lib;
    i->minimum_initialization_level=GDEXTENSION_INITIALIZATION_SCENE;
    i->initialize=init; i->deinitialize=destroy; i->userdata=NULL;
    return 1;
}
