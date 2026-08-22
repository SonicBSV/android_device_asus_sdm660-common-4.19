#define LOG_TAG "fingerprint-asus"

#include "BiometricsFingerprint.h"

#include <android-base/logging.h>
#include <android/binder_manager.h>
#include <android/binder_process.h>
#include <hidl/HidlTransportSupport.h>

using ::aidl::android::hardware::biometrics::fingerprint::BiometricsFingerprint;

int main(int /*argc*/, char* argv[]) {
    // Инициализация стандартного логгера Android base
    android::base::InitLogging(argv, android::base::LogdLogger(android::base::SYSTEM));

    LOG(INFO) << "Fingerprint AIDL HAL service (asus) starting";

    // Инициализируем HIDL hwbinder thread pool ДО загрузки блоба.
    // fingerprint.sdm660.so при open() вызывает vendor.goodix registerAsService() через hwbinder.
    android::hardware::configureRpcThreadpool(2, false);

    // AIDL binder thread pool
    ABinderProcess_setThreadPoolMaxThreadCount(4);
    ABinderProcess_startThreadPool();

    auto service = BiometricsFingerprint::create();
    if (!service) {
        LOG(FATAL) << "Failed to create BiometricsFingerprint HAL instance";
        return EXIT_FAILURE;
    }

    const std::string instance =
        std::string(BiometricsFingerprint::descriptor) + "/default";

    binder_status_t status = AServiceManager_addService(
        service->asBinder().get(), instance.c_str());

    if (status != STATUS_OK) {
        LOG(FATAL) << "Failed to register AIDL service: " << instance
                   << ", error status: " << status;
        return EXIT_FAILURE;
    }

    LOG(INFO) << "Service successfully registered as: " << instance;

    ABinderProcess_joinThreadPool();

    LOG(ERROR) << "Fingerprint AIDL service has terminated unexpectedly";
    return EXIT_FAILURE;
}
