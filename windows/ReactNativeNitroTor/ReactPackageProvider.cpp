#include "pch.h"

#include "ReactPackageProvider.h"
#if __has_include("ReactPackageProvider.g.cpp")
#include "ReactPackageProvider.g.cpp"
#endif

#include "..\..\cpp\CxxReactNativeNitroTorModule.hpp"
#include <TurboModuleProvider.h>

using namespace winrt::Microsoft::ReactNative;

namespace winrt::ReactNativeNitroTor::implementation
{

void ReactPackageProvider::CreatePackage(IReactPackageBuilder const &packageBuilder) noexcept
{
  AddTurboModuleProvider<::craby::reactnativenitrotor::modules::CxxReactNativeNitroTorModule>(
      packageBuilder,
      L"ReactNativeNitroTor");
}

} // namespace winrt::ReactNativeNitroTor::implementation
