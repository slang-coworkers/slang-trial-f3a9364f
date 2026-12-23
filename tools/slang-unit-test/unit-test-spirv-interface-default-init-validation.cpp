// unit-test-spirv-interface-default-init-validation.cpp
//
// Repro for issue #9191: default-initialized interface variables.
// An interface type is existential: the concrete type implementing it cannot
// be known while checking, so such a value has no default value. Compiling
// code that default-initializes an interface-typed variable used to be
// accepted and produced invalid SPIR-V; the expected behavior is now a
// front-end diagnostic that rejects the module before any target code
// generation runs.

#include "slang-com-ptr.h"
#include "slang.h"
#include "unit-test/slang-unit-test.h"

using namespace Slang;

SLANG_UNIT_TEST(spirvInterfaceDefaultInitValidation)
{
    ComPtr<slang::IGlobalSession> globalSession;
    SLANG_CHECK_ABORT(
        slang_createGlobalSession(SLANG_API_VERSION, globalSession.writeRef()) == SLANG_OK);

    slang::TargetDesc targetDesc = {};
    targetDesc.format = SLANG_SPIRV;
    targetDesc.profile = globalSession->findProfile("spirv_1_5");

    slang::SessionDesc sessionDesc = {};
    sessionDesc.targetCount = 1;
    sessionDesc.targets = &targetDesc;

    ComPtr<slang::ISession> session;
    SLANG_CHECK_ABORT(globalSession->createSession(sessionDesc, session.writeRef()) == SLANG_OK);

    const char* source = R"SLANG(
        interface IHelper
        {
            int getVal();
        }

        struct HelperImpl1 : IHelper
        {
            int storedVal;
            int getVal() { return storedVal; }
        }

        IHelper test(int val)
        {
            IHelper ret = { };

            switch (val % 4)
            {
            case 0:
                ret = { HelperImpl1(val) };
                break;
            default:
                break;
            }

            return ret;
        }

        RWStructuredBuffer<int> gOutputBuffer;

        [numthreads(4, 1, 1)]
        void computeMain(uint3 dispatchThreadID : SV_DispatchThreadID)
        {
            uint tid = dispatchThreadID.x;
            IHelper helper = test(int(tid));
            int outputVal = helper.getVal();
            gOutputBuffer[tid] = outputVal;
        }
    )SLANG";

    ComPtr<slang::IBlob> diagnostics;
    auto module =
        session->loadModuleFromSourceString("m", "test.slang", source, diagnostics.writeRef());

    // The module must be rejected for default-initializing `ret`.
    SLANG_CHECK_ABORT(module == nullptr);

    // ... and the diagnostics must say why.
    SLANG_CHECK_ABORT(diagnostics != nullptr);
    String diagnosticText(UnownedStringSlice(
        (const char*)diagnostics->getBufferPointer(),
        (Int)diagnostics->getBufferSize()));
    SLANG_CHECK_ABORT(
        diagnosticText.contains("cannot default-initialize a value of interface type 'IHelper'"));
}
