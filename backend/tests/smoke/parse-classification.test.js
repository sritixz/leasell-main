/**
 * Smoke Test: AI Classification Accuracy
 * Tests the parse service with ambiguous and edge case messages
 * to ensure proper classification between availability and requirement
 */

const { parseChatExport } = require('../../src/services/parse.service');

// Test cases with expected classifications
const testCases = [
  {
    name: 'Clear Availability - English',
    chat: `[1/20/2024, 10:30 AM] Rajesh: 2BHK available in Bandra West
Price: 45 Lakhs
Contact: Rajesh - 9876543210`,
    expected: 'availability',
  },
  {
    name: 'Clear Requirement - English',
    chat: `[1/20/2024, 10:35 AM] Priya: Looking for 2BHK in Bandra
Budget: 40-50 Lakhs
Contact me: 9876543211`,
    expected: 'requirement',
  },
  {
    name: 'Availability - Hindi',
    chat: `[1/20/2024, 11:00 AM] Amit: 3BHK flat available hai Andheri mein
Price: 1.2 Cr
Milega immediately
Contact: 9876543212`,
    expected: 'availability',
  },
  {
    name: 'Requirement - Hindi',
    chat: `[1/20/2024, 11:15 AM] Sunita: 2BHK chahiye Mumbai mein
Budget: 50 Lakhs tak
Urgent zarurat hai
Call: 9876543213`,
    expected: 'requirement',
  },
  {
    name: 'Availability - Hinglish',
    chat: `[1/20/2024, 12:00 PM] Karan: Property available hai boss
3BHK Koramangala
80 Lakhs
Bechna hai urgently
9876543214`,
    expected: 'availability',
  },
  {
    name: 'Requirement - Hinglish',
    chat: `[1/20/2024, 12:30 PM] Neha: 2BHK flat chahiye Bangalore mein
Budget 60L
Koi hai kya available?
9876543215`,
    expected: 'requirement',
  },
  {
    name: 'Ambiguous - Has contact but asking',
    chat: `[1/20/2024, 1:00 PM] Vikram: Anyone has 2BHK in Pune?
Budget 50 Lakhs
Contact: Vikram 9876543216`,
    expected: 'requirement', // Asking = requirement
  },
  {
    name: 'Ambiguous - Broker offering',
    chat: `[1/20/2024, 1:30 PM] Broker: I have multiple properties available
2BHK, 3BHK in Bandra
Contact for details: 9876543217`,
    expected: 'availability', // "I have" = availability
  },
  {
    name: 'Availability - Owner selling',
    chat: `[1/20/2024, 2:00 PM] Owner: Selling my flat
3BHK HSR Layout
1.5 Cr negotiable
Owner direct: 9876543218`,
    expected: 'availability',
  },
  {
    name: 'Requirement - Buyer searching',
    chat: `[1/20/2024, 2:30 PM] Buyer: Need 3BHK urgently
HSR Layout or Koramangala
Budget 1.5 Cr
Please help: 9876543219`,
    expected: 'requirement',
  },
  {
    name: 'Availability - For rent',
    chat: `[1/20/2024, 3:00 PM] Landlord: 2BHK for rent
Whitefield, Bangalore
25k per month
Available from Feb 1
9876543220`,
    expected: 'availability',
  },
  {
    name: 'Requirement - Looking to rent',
    chat: `[1/20/2024, 3:30 PM] Tenant: Looking for 2BHK on rent
Whitefield area
Budget 25-30k
Needed by Feb 1
9876543221`,
    expected: 'requirement',
  },
  {
    name: 'Ambiguous - Question format',
    chat: `[1/20/2024, 4:00 PM] User: Does anyone know if there's a 2BHK available in Bandra?
Budget around 50L
Let me know: 9876543222`,
    expected: 'requirement', // Question = searching
  },
  {
    name: 'Availability - Ready to sell',
    chat: `[1/20/2024, 4:30 PM] Seller: Ready to sell 3BHK
Indiranagar, prime location
90 Lakhs
Immediate possession
Contact: 9876543223`,
    expected: 'availability',
  },
  {
    name: 'Requirement - Interested in buying',
    chat: `[1/20/2024, 5:00 PM] Buyer: Interested in buying 3BHK
Indiranagar preferred
Budget 80-90 Lakhs
Serious buyer: 9876543224`,
    expected: 'requirement',
  },
  {
    name: 'Ambiguous - Broker listing (should be availability)',
    chat: `[1/20/2024, 5:30 PM] Agent: Property listing:
2BHK Santacruz West
2.4 Lakhs
1700 sqft
Contact agent: 9876543225`,
    expected: 'availability', // Listing = availability
  },
  {
    name: 'Requirement - Client requirement',
    chat: `[1/20/2024, 6:00 PM] Agent: Client requirement:
3BHK in South Mumbai
Budget 2-3 Cr
Urgent requirement
Agent: 9876543226`,
    expected: 'requirement', // "requirement" keyword
  },
  {
    name: 'Availability - Multiple properties',
    chat: `[1/20/2024, 6:30 PM] Builder: New project launched
2BHK, 3BHK available
Sarjapur Road
Starting 60 Lakhs
Sales: 9876543227`,
    expected: 'availability',
  },
  {
    name: 'Requirement - Searching multiple options',
    chat: `[1/20/2024, 7:00 PM] Buyer: Searching for 2BHK or 3BHK
Sarjapur Road area
Budget 60-80 Lakhs
Please share options: 9876543228`,
    expected: 'requirement',
  },
  {
    name: 'Edge Case - No clear indicator',
    chat: `[1/20/2024, 7:30 PM] User: 2BHK Bandra
50 Lakhs
9876543229`,
    expected: 'availability', // Default with contact = availability
  },
];

async function runSmokeTest() {
  console.log('\n🧪 SMOKE TEST: AI Classification Accuracy\n');
  console.log('=' .repeat(70));
  
  let passed = 0;
  let failed = 0;
  const failures = [];
  
  for (const testCase of testCases) {
    try {
      console.log(`\n📝 Test: ${testCase.name}`);
      console.log(`   Input: ${testCase.chat.substring(0, 80)}...`);
      console.log(`   Expected: ${testCase.expected}`);
      
      const result = await parseChatExport(testCase.chat);
      
      if (result.length === 0) {
        console.log(`   ❌ FAIL: No listings extracted`);
        failed++;
        failures.push({
          name: testCase.name,
          expected: testCase.expected,
          actual: 'no listings',
          reason: 'AI did not extract any listings',
        });
        continue;
      }
      
      const actual = result[0].classification;
      console.log(`   Actual: ${actual}`);
      
      if (actual === testCase.expected) {
        console.log(`   ✅ PASS`);
        passed++;
      } else {
        console.log(`   ❌ FAIL: Expected ${testCase.expected}, got ${actual}`);
        failed++;
        failures.push({
          name: testCase.name,
          expected: testCase.expected,
          actual: actual,
          reason: 'Classification mismatch',
        });
      }
    } catch (error) {
      console.log(`   ❌ ERROR: ${error.message}`);
      failed++;
      failures.push({
        name: testCase.name,
        expected: testCase.expected,
        actual: 'error',
        reason: error.message,
      });
    }
  }
  
  console.log('\n' + '='.repeat(70));
  console.log('\n📊 RESULTS:');
  console.log(`   ✅ Passed: ${passed}/${testCases.length}`);
  console.log(`   ❌ Failed: ${failed}/${testCases.length}`);
  console.log(`   📈 Accuracy: ${((passed / testCases.length) * 100).toFixed(1)}%`);
  
  if (failures.length > 0) {
    console.log('\n❌ FAILED TESTS:');
    failures.forEach((f, i) => {
      console.log(`\n   ${i + 1}. ${f.name}`);
      console.log(`      Expected: ${f.expected}`);
      console.log(`      Actual: ${f.actual}`);
      console.log(`      Reason: ${f.reason}`);
    });
  }
  
  console.log('\n' + '='.repeat(70));
  
  // Exit with appropriate code
  if (failed > 0) {
    console.log('\n⚠️  Some tests failed. Review the AI prompt if accuracy is below 80%.\n');
    process.exit(1);
  } else {
    console.log('\n🎉 All tests passed! Classification is working correctly.\n');
    process.exit(0);
  }
}

// Run if called directly
if (require.main === module) {
  runSmokeTest().catch((error) => {
    console.error('\n💥 Test suite crashed:', error);
    process.exit(1);
  });
}

module.exports = { runSmokeTest, testCases };
